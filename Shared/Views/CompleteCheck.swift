import SwiftUI
#if os(iOS)
import UIKit
#endif

/// A task's circle: a tap finishes the task. It fills with Limone with a pop and its pencil
/// tick draws itself, then the task drops to Done at the foot of the list, ticked the same
/// way, where a tap brings it back. (The sun is for the whole day done, not one task.)
struct CompleteCheck: View {
    let size: CGFloat
    /// Struck through and on its way: shown ticked.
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
    @State private var filled = false
    @State private var tickDraw: CGFloat = 0
    @State private var popped = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.butter.opacity(highlighted ? 0.35 : 0))
                .frame(width: size, height: size)
            Circle()
                .fill(Theme.butter)
                .frame(width: size, height: size)
                .scaleEffect(filled || isStruck ? 1 : 0)
            PencilStroke(shape: Circle(), color: Theme.ink, opacity: 1, width: size > 24 ? 1.6 : 1.4)
                .frame(width: size, height: size)
            SketchTick(size: size * 0.66, progress: isStruck ? 1 : tickDraw)
        }
        .scaleEffect(popped ? 1.12 : 1)
        .frame(width: box, height: box)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onChange(of: isStruck) { _, struck in
            // Brought back: its circle starts empty again.
            if !struck { filled = false; tickDraw = 0 }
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
        guard !isStruck, !filled else { return }
        #if os(iOS)
        if hapticsOn { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        #endif
        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.5)) {
            filled = true
            popped = !reduceMotion
        }
        // Back to its own size before it drops, the size of the ticks in Done.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) { popped = false }
        }
        // The short stroke, then the long one, quick as a pencil.
        withAnimation(reduceMotion ? nil : .easeOut(duration: SketchTick.drawDuration)) {
            tickDraw = 1
        }
        // The tick is drawn before the task is struck through and drops.
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.22)) { onComplete() }
    }
}
