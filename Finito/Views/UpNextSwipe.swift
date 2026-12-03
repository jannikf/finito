import SwiftUI

/// How far the Up Next card's contents have slid left, for `TaskRow` to apply inside the
/// card, so the paper itself never moves.
private struct UpNextSlideKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var upNextSlide: CGFloat {
        get { self[UpNextSlideKey.self] }
        set { self[UpNextSlideKey.self] = newValue }
    }
}

/// Removing the Up Next card, in the notebook's own hand. The system swipe slid the big
/// taped card off the screen from under Gazza and showed a plain red pill. Here the paper
/// stays where it is, still under Gazza; the task slides left inside it and a red tag in
/// the tape's pigment appears on its right. Tap the tag, or swipe all the way, and the task
/// slides out of the card, which stays for the next one.
struct UpNextSwipe: ViewModifier {
    var enabled: Bool
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var start: CGFloat = 0
    /// Decided on the first movement: horizontal drags are ours, vertical ones scroll.
    @State private var horizontal: Bool?
    @State private var tossed = false

    private static let reveal: CGFloat = 104
    private static let throughAt: CGFloat = 220
    private var open: Bool { offset <= -Self.reveal + 1 }

    func body(content: Content) -> some View {
        content
            .environment(\.upNextSlide, offset)
            // While the tag shows, a tap on the card only puts it back.
            .overlay {
                if open {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { settle(at: 0) }
                }
            }
            .overlay(alignment: .trailing) {
                if enabled && offset < 0 && !tossed {
                    RemoveTag(width: -offset, reveal: Self.reveal)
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
        // The task slides out of the card; the card stays for the next task.
        withAnimation(.easeIn(duration: 0.22)) {
            offset = -520
            tossed = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            onRemove()
            offset = 0
            tossed = false
        }
    }
}

/// A strip of red tape with "Remove" lettered on it, stuck inside the card's right side.
/// It grows with the swipe and its words show once there is room for them.
private struct RemoveTag: View {
    var width: CGFloat
    var reveal: CGFloat

    private var shown: Double { Double(min(1, max(0, (width - 40) / (reveal - 40)))) }

    var body: some View {
        Pigment(shape: SketchShape(radius: 8, wobble: 1.4), color: Theme.pomodoro.opacity(0.92))
            .overlay {
                VStack(spacing: 3) {
                    SketchGlyph(kind: .trash, size: 22, color: Theme.ivory)
                    Text("Remove")
                        .font(Theme.hand(20))
                        .foregroundStyle(Theme.ivory)
                        .fixedSize()
                }
                .opacity(shown)
                .scaleEffect(0.85 + 0.15 * shown)
            }
            .frame(width: max(0, min(width, reveal + 60) - 14))
            .padding(.vertical, 10)
            .padding(.trailing, 10)
            .rotationEffect(.degrees(-1.5))
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }
}
