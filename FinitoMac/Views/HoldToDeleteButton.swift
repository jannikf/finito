import AppKit
import SwiftUI

/// A quiet pencil eraser. The ring measures the hold; releasing restores the title.
/// No shaking, wobbling or continuous animation runs while the row is idle.
struct HoldToDeleteButton: View {
    static let defaultHold: Double = 3
    static let holdRange: ClosedRange<Double> = 0.5...4

    var onDelete: () -> Void
    var onEraseProgress: (CGFloat) -> Void = { _ in }
    /// Reports when a hold starts and ends, so the row can stay put while it runs.
    var onHoldChange: (Bool) -> Void = { _ in }

    @AppStorage(SettingsKey.deleteHold) private var holdSetting = HoldToDeleteButton.defaultHold
    @State private var holding = false
    @State private var progress: CGFloat = 0
    @State private var hold: Task<Void, Never>?

    private let size: CGFloat = 22
    /// The hold time from Settings, kept within the allowed range.
    private var holdDuration: Double {
        min(max(holdSetting, Self.holdRange.lowerBound), Self.holdRange.upperBound)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.danger.opacity(holding ? 0.12 : 0))
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.danger, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            eraserIcon
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let inside = CGRect(x: -4, y: -4, width: size + 8, height: size + 8).contains(value.location)
                    if !inside { cancel() } else if !holding && hold == nil { start() }
                }
                .onEnded { _ in cancel() }
        )
        .help("Hold to remove")
        .accessibilityElement()
        .accessibilityLabel("Remove task")
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(holding ? "Release to cancel" : "Hold to remove")
        .accessibilityAction { onDelete() }
        // Leaving mid-hold (a sync strikes the task, say) must hand the row back its title
        // and its hold state, not just stop the timer.
        .onDisappear { cancel() }
    }

    private var eraserIcon: some View {
        SketchGlyph(kind: .eraser, size: 15, color: holding ? Theme.danger : Theme.faded)
    }

    private func start() {
        holding = true
        onHoldChange(true)
        withAnimation(.linear(duration: holdDuration)) {
            progress = 1
            onEraseProgress(1)
        }
        hold = Task { @MainActor in
            try? await Task.sleep(for: .seconds(holdDuration))
            guard !Task.isCancelled, holding else { return }
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
            holding = false
            hold = nil
            onHoldChange(false)
            onDelete()
        }
    }

    private func cancel() {
        hold?.cancel()
        hold = nil
        guard holding else { return }
        holding = false
        onHoldChange(false)
        withAnimation(.easeOut(duration: 0.2)) {
            progress = 0
            onEraseProgress(0)
        }
    }
}
