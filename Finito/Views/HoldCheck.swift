import SwiftUI
import UIKit

/// A task's circle, finished by holding it rather than tapping, so a stray touch while
/// scrolling or reaching for a task can't tick one off. Held, it fills with Limone from the
/// middle; full, it turns into a little sun, which then flies to today's sun in the header.
/// Let go too soon and the fill drains away again.
struct HoldCheck: View {
    static let holdDuration: Double = 0.6

    let size: CGFloat
    /// Struck through and on its way: shown as the sun.
    let isStruck: Bool
    let title: String
    let isUpNext: Bool
    let onComplete: () -> Void

    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fill: CGFloat = 0
    @State private var sunny = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.butter)
                .frame(width: size, height: size)
                .scaleEffect(sunny || isStruck ? 1 : fill)
            SketchSun(size: size, rays: sunny || isStruck ? 1 : 0)
        }
        .scaleEffect(sunny || isStruck ? 1.12 : 1 + 0.08 * fill)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: Self.holdDuration, maximumDistance: 14) {
            finish()
        } onPressingChanged: { pressing in
            if pressing { beginHold() } else {
                // When the hold completes, this comes along with it; leave the sun be.
                DispatchQueue.main.async { if !sunny { drain() } }
            }
        }
        .onChange(of: isStruck) { _, struck in
            // Undo brings the task back: its circle starts empty again.
            if !struck { sunny = false; fill = 0 }
        }
        .accessibilityElement()
        .accessibilityLabel("Complete \(title)")
        .accessibilityValue(isUpNext ? "Up next" : "")
        .accessibilityHint("Hold to complete")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onComplete() }
        .accessibilityIdentifier("complete-\(title)")
    }

    private func beginHold() {
        guard !isStruck, !sunny else { return }
        if hapticsOn { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6) }
        withAnimation(.linear(duration: Self.holdDuration)) { fill = 1 }
    }

    private func drain() {
        guard !isStruck else { return }
        withAnimation(.easeOut(duration: 0.22)) { fill = 0 }
    }

    private func finish() {
        guard !isStruck, !sunny else { return }
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.5)) {
            sunny = true
            fill = 1
        }
        // A moment to see the sun come out before the task is struck through and it flies.
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.22)) { onComplete() }
    }
}
