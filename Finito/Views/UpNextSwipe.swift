import SwiftUI

/// Removing the Up Next card, in the notebook's own hand. The system swipe slid the big
/// taped card off the screen from under Gazza and showed a plain red pill. Here the card
/// keeps its place and draws its right edge in, making room for a red tag in the tape's
/// pigment. Tap the tag, or swipe all the way, and the card is tossed off to the left.
struct UpNextSwipe: ViewModifier {
    var enabled: Bool
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var start: CGFloat = 0
    /// Decided on the first movement: horizontal drags are ours, vertical ones scroll.
    @State private var horizontal: Bool?
    @State private var tossed = false
    @State private var tossOffset: CGFloat = 0

    private static let reveal: CGFloat = 108
    private static let throughAt: CGFloat = 220
    private var open: Bool { offset <= -Self.reveal + 1 }
    private var progress: CGFloat { min(1, -offset / Self.reveal) }

    func body(content: Content) -> some View {
        content
            // While the tag shows, a tap on the card only puts it back.
            .overlay {
                if open {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { settle(at: 0) }
                }
            }
            // The card narrows from the right; the task stays readable.
            .padding(.trailing, min(-offset, Self.reveal + 40))
            .rotationEffect(.degrees(Double(progress) * -0.8), anchor: .leading)
            .offset(x: tossOffset)
            .opacity(tossed ? 0 : 1)
            .background(alignment: .trailing) {
                if enabled && offset < 0 {
                    RemoveTag(progress: progress)
                        .padding(.trailing, 4)
                        .onTapGesture { toss() }
                }
            }
            .simultaneousGesture(drag, including: enabled ? .all : .subviews)
            .onChange(of: enabled) { _, on in if !on { offset = 0; start = 0 } }
            .accessibilityAction(named: "Remove") { if enabled { onRemove() } }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                if horizontal == nil {
                    horizontal = abs(value.translation.width) > abs(value.translation.height)
                    start = offset
                }
                guard horizontal == true else { return }
                let x = start + value.translation.width
                // Paper resists: a little give to the right, a pull past the tag to the left.
                offset = x > 0 ? x * 0.15 : (x < -Self.reveal ? -Self.reveal + (x + Self.reveal) * 0.6 : x)
            }
            .onEnded { value in
                defer { horizontal = nil }
                guard horizontal == true else { return }
                let x = start + value.translation.width
                let flung = start + value.predictedEndTranslation.width
                if x < -Self.throughAt || (flung < -Self.throughAt * 1.5 && x < -Self.reveal * 0.6) {
                    toss()
                } else {
                    settle(at: x < -Self.reveal / 2 ? -Self.reveal : 0)
                }
            }
    }

    private func settle(at x: CGFloat) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { offset = x }
    }

    private func toss() {
        withAnimation(.easeIn(duration: 0.22)) {
            tossOffset = -460
            tossed = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            onRemove()
            offset = 0
            tossOffset = 0
            tossed = false
        }
    }
}

/// A torn strip of red tape with "Remove" lettered on it, under the Up Next card.
private struct RemoveTag: View {
    var progress: CGFloat

    var body: some View {
        VStack(spacing: 4) {
            SketchGlyph(kind: .trash, size: 22, color: Theme.ivory)
            Text("Remove")
                .font(Theme.hand(20))
                .foregroundStyle(Theme.ivory)
        }
        .frame(width: 92, height: 78)
        .background { Pigment(shape: SketchShape(radius: 6, wobble: 1.6), color: Theme.pomodoro.opacity(0.92)) }
        .rotationEffect(.degrees(-3))
        .scaleEffect(0.85 + 0.15 * progress)
        .opacity(Double(min(1, progress * 1.6)))
        .contentShape(Rectangle())
        .accessibilityHidden(true)
    }
}
