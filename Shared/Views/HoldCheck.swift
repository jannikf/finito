import SwiftUI
#if os(iOS)
import UIKit
#endif

/// A task's circle, finished by holding it rather than tapping, so a stray touch while
/// scrolling or reaching for a task can't tick one off. Held, it fills with Limone from the
/// middle; full, it turns into a little sun, which then flies to today's sun in the header.
/// Let go too soon and the fill drains away again. On the Mac the press is the pointer's.
struct HoldCheck: View {
    /// Seconds a task's circle is held to finish it, unless changed in Settings.
    static let defaultHold: Double = 0.35
    /// The longest Settings offers.
    static let longestHold: Double = 1.0

    let size: CGFloat
    /// Struck through and on its way: shown as the sun.
    let isStruck: Bool
    let title: String
    let isUpNext: Bool
    let onComplete: () -> Void
    /// The square it answers presses in; at least 44 on iPhone.
    var box: CGFloat = 44
    /// The pointer is over its row (Mac): the circle warms a little, inviting the press.
    var highlighted = false

    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    /// 0 is instant: a tap finishes the task.
    @AppStorage(SettingsKey.holdDuration) private var holdDuration = HoldCheck.defaultHold
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fill: CGFloat = 0
    @State private var sunny = false
    @State private var rayDraw: CGFloat = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.butter.opacity(highlighted ? 0.35 : 0))
                .frame(width: size, height: size)
            Circle()
                .fill(Theme.butter)
                .frame(width: size, height: size)
                .scaleEffect(sunny || isStruck ? 1 : fill)
            SketchSun(size: size, rays: isStruck ? 1 : rayDraw)
        }
        .scaleEffect(sunny || isStruck ? 1.12 : 1 + 0.08 * fill)
        .frame(width: box, height: box)
        .contentShape(Rectangle())
        .modifier(CompleteGesture(hold: holdDuration, finish: finish, begin: beginHold, release: {
            // When the hold completes, this comes along with it; leave the sun be.
            DispatchQueue.main.async { if !sunny { drain() } }
        }))
        .onChange(of: isStruck) { _, struck in
            // Undo brings the task back: its circle starts empty again.
            if !struck { sunny = false; fill = 0; rayDraw = 0 }
        }
        .accessibilityElement()
        // A double-tap completes it under VoiceOver, however long the hold is set to; one
        // already finished, on its way off the list, reads as done and does nothing.
        .accessibilityLabel(isStruck ? "\(title), done" : "Complete \(title)")
        .accessibilityValue(isUpNext ? "Up next" : "")
        .accessibilityHint(isStruck ? "" : "Completes the task")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if !isStruck { onComplete() } }
        .accessibilityIdentifier("complete-\(title)")
    }

    private func beginHold() {
        guard !isStruck, !sunny else { return }
        #if os(iOS)
        if hapticsOn { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.6) }
        #endif
        withAnimation(.linear(duration: holdDuration)) { fill = 1 }
    }

    private func drain() {
        guard !isStruck else { return }
        withAnimation(.easeOut(duration: 0.22)) { fill = 0 }
    }

    private func finish() {
        guard !isStruck, !sunny else { return }
        #if os(iOS)
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        #endif
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.5)) {
            sunny = true
            fill = 1
        }
        withAnimation(reduceMotion ? nil : .linear(duration: SketchSun.drawDuration)) {
            rayDraw = 1
        }
        // Finish the 150 ms brush flourish before the task is struck through and flies.
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.22)) { onComplete() }
    }
}

/// Finishes a task on a hold of `hold` seconds, or on a tap when it's 0.
private struct CompleteGesture: ViewModifier {
    let hold: Double
    let finish: () -> Void
    let begin: () -> Void
    let release: () -> Void

    func body(content: Content) -> some View {
        if hold > 0 {
            content.onLongPressGesture(minimumDuration: hold, maximumDistance: 14) {
                finish()
            } onPressingChanged: { pressing in
                if pressing { begin() } else { release() }
            }
        } else {
            content.onTapGesture { finish() }
        }
    }
}

// MARK: - Hold to complete

extension HoldCheck {
    /// "0.35 s", or "Instant" when a tap does it.
    static func holdLabel(_ seconds: Double) -> String {
        seconds > 0 ? seconds.formatted(.number.precision(.fractionLength(2))) + " s" : String(localized: "Instant")
    }
}
