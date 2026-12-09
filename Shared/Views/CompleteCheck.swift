import SwiftUI
#if os(iOS)
import UIKit
#endif

/// A task's circle: a tap finishes the task. It fills with Limone and turns into a little
/// sun, and the task drops to Done at the foot of the list, where a tap brings it back.
struct CompleteCheck: View {
    let size: CGFloat
    /// Struck through and on its way: shown as the sun.
    let isStruck: Bool
    let title: String
    let isUpNext: Bool
    let onComplete: () -> Void
    /// The square it answers taps in; at least 44 on iPhone.
    var box: CGFloat = 44
    /// The pointer is over its row (Mac): the circle warms a little, inviting the click.
    var highlighted = false

    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                .scaleEffect(sunny || isStruck ? 1 : 0)
            SketchSun(size: size, rays: isStruck ? 1 : rayDraw)
        }
        .scaleEffect(sunny || isStruck ? 1.12 : 1)
        .frame(width: box, height: box)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onChange(of: isStruck) { _, struck in
            // Brought back: its circle starts empty again.
            if !struck { sunny = false; rayDraw = 0 }
        }
        .accessibilityElement()
        // One already finished, on its way off the list, reads as done and does nothing.
        .accessibilityLabel(isStruck ? "\(title), done" : "Complete \(title)")
        .accessibilityValue(isUpNext ? "Up next" : "")
        .accessibilityHint(isStruck ? "" : "Completes the task")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if !isStruck { onComplete() } }
        .accessibilityIdentifier("complete-\(title)")
    }

    private func finish() {
        guard !isStruck, !sunny else { return }
        #if os(iOS)
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        #endif
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.5)) {
            sunny = true
        }
        withAnimation(reduceMotion ? nil : .linear(duration: SketchSun.drawDuration)) {
            rayDraw = 1
        }
        // Finish the 150 ms brush flourish before the task is struck through and drops.
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.22)) { onComplete() }
    }
}
