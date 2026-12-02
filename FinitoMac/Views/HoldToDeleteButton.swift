import AppKit
import SwiftUI

/// A trash button that removes only after being held down. While held, a red ring
/// fills around the icon and the can starts to shake; letting go early rewinds it.
struct HoldToDeleteButton: View {
    static let defaultHold: Double = 3
    static let holdRange: ClosedRange<Double> = 0.5...4

    var onDelete: () -> Void
    /// Reports when a hold starts and ends, so the row can stay put while it runs.
    var onHoldChange: (Bool) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                .stroke(Theme.danger, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            trashIcon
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
        .accessibilityAction { onDelete() }
        .onDisappear { hold?.cancel() }
    }

    private var trashIcon: some View {
        Image(systemName: holding ? "trash.fill" : "trash")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(holding ? Theme.danger : Theme.faded)
            .scaleEffect(holding ? 0.9 : 1)
            .phaseAnimator([0.0, -1.0, 1.0]) { icon, phase in
                // A small shake that grows as the hold nears the end.
                icon.rotationEffect(.degrees(holding && !reduceMotion ? phase * (4 + 8 * progress) : 0),
                                    anchor: .bottom)
            } animation: { _ in .easeInOut(duration: 0.07) }
            .animation(.easeOut(duration: 0.15), value: holding)
    }

    private func start() {
        holding = true
        onHoldChange(true)
        withAnimation(.linear(duration: holdDuration)) { progress = 1 }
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
        withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
    }
}
