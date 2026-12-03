import SwiftUI
import UIKit

/// How far a task's contents have slid left, for `TaskRow` to apply inside the row or the
/// Up Next card, so the paper and the ruled line never move.
private struct TaskSlideKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var taskSlide: CGFloat {
        get { self[TaskSlideKey.self] }
        set { self[TaskSlideKey.self] = newValue }
    }
}

/// Swipe to remove, in the notebook's own hand. The system swipe slid the big taped Up Next
/// card off the screen from under Gazza and showed a plain red pill. Here the paper stays
/// where it is; the task slides left inside it and a red tag in the tape's pigment appears
/// on its right. Tap the tag, or swipe all the way, and the task slides out. One task is
/// open at a time.
struct TaskSwipe: ViewModifier {
    let id: UUID
    @Binding var openID: UUID?
    var card: Bool
    var enabled: Bool
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var start: CGFloat = 0
    /// Decided on the first movement: horizontal drags are ours, vertical ones scroll.
    @State private var horizontal: Bool?
    @State private var tossed = false

    private var reveal: CGFloat { card ? 104 : 96 }
    private static let throughAt: CGFloat = 220
    private var open: Bool { offset <= -reveal + 1 }

    func body(content: Content) -> some View {
        content
            .environment(\.taskSlide, offset)
            // While the tag shows, a tap on the task only puts it back.
            .overlay {
                if open {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { settle(at: 0) }
                }
            }
            .overlay(alignment: .trailing) {
                if enabled && offset < 0 && !tossed {
                    RemoveTag(width: -offset, reveal: reveal, card: card)
                        .onTapGesture { toss() }
                }
            }
            .modifier(Sideways(enabled: enabled, drag: drag, began: began, moved: moved, ended: ended))
            .onChange(of: enabled) { _, on in if !on { offset = 0; start = 0 } }
            // Opening another task closes this one.
            .onChange(of: openID) { _, other in if other != id && offset != 0 && !tossed { settle(at: 0) } }
            .accessibilityAction(named: "Remove") { if enabled { onRemove() } }
    }

    /// iOS 17's fallback. On iOS 18 a SwiftUI drag on every row stops the list scrolling,
    /// so there a UIKit pan that only starts sideways takes over (`Sideways`).
    private var drag: some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { value in
                if horizontal == nil {
                    horizontal = abs(value.translation.width) > abs(value.translation.height)
                    if horizontal == true { began() }
                }
                guard horizontal == true else { return }
                moved(value.translation.width)
            }
            .onEnded { value in
                defer { horizontal = nil }
                guard horizontal == true else { return }
                ended(value.translation.width,
                      fling: value.predictedEndTranslation.width - value.translation.width)
            }
    }

    private func began() {
        start = offset
        openID = id
    }

    private func moved(_ dx: CGFloat) {
        let x = start + dx
        // Paper resists: a little give to the right, a pull past the tag to the left.
        offset = x > 0 ? x * 0.15 : (x < -reveal ? -reveal + (x + reveal) * 0.6 : x)
    }

    /// `fling` is how much further the finger's speed would carry it.
    private func ended(_ dx: CGFloat, fling: CGFloat) {
        let x = start + dx
        if x < -Self.throughAt || (x + fling < -Self.throughAt * 1.5 && x < -reveal * 0.6) {
            toss()
        } else {
            settle(at: x < -reveal / 2 ? -reveal : 0)
        }
    }

    private func settle(at x: CGFloat) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { offset = x }
    }

    private func toss() {
        // The task slides out; the paper stays (for the next task, on the card).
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

/// A strip of red tape with "Remove" lettered on it, stuck inside the task's right side:
/// stacked on the Up Next card, side by side on a plain row. It grows with the swipe and
/// its words show once there is room for them.
private struct RemoveTag: View {
    var width: CGFloat
    var reveal: CGFloat
    var card: Bool

    private var shown: Double { Double(min(1, max(0, (width - 40) / (reveal - 40)))) }

    var body: some View {
        Pigment(shape: SketchShape(radius: card ? 8 : 6, wobble: card ? 1.4 : 1.1),
                color: Theme.pomodoro.opacity(0.92))
            .overlay {
                words
                    .opacity(shown)
                    .scaleEffect(0.85 + 0.15 * shown)
            }
            .frame(width: max(0, min(width, reveal + 60) - (card ? 14 : 6)))
            .padding(.vertical, card ? 10 : 5)
            .padding(.trailing, card ? 10 : 2)
            .rotationEffect(.degrees(card ? -1.5 : -1))
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }

    @ViewBuilder private var words: some View {
        let label = Text("Remove").font(Theme.hand(card ? 20 : 18)).foregroundStyle(Theme.ivory).fixedSize()
        if card {
            VStack(spacing: 3) {
                SketchGlyph(kind: .trash, size: 22, color: Theme.ivory)
                label
            }
        } else {
            HStack(spacing: 4) {
                SketchGlyph(kind: .trash, size: 16, color: Theme.ivory)
                label
            }
        }
    }
}

/// Attaches the sideways swipe: a UIKit pan on iOS 18 and later, which lets vertical drags
/// through to the list; the SwiftUI drag on iOS 17.
private struct Sideways<G: Gesture>: ViewModifier {
    var enabled: Bool
    var drag: G
    var began: () -> Void
    var moved: (CGFloat) -> Void
    var ended: (CGFloat, CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(SidewaysPan(enabled: enabled, began: began, moved: moved, ended: ended))
        } else {
            content.simultaneousGesture(drag, including: enabled ? .all : .subviews)
        }
    }
}

@available(iOS 18.0, *)
private struct SidewaysPan: UIGestureRecognizerRepresentable {
    var enabled: Bool
    var began: () -> Void
    var moved: (CGFloat) -> Void
    var ended: (CGFloat, CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Judge { Judge() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        pan.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let dx = pan.translation(in: pan.view).x
        switch pan.state {
        case .began: began(); moved(dx)
        case .changed: moved(dx)
        case .ended, .cancelled:
            // Roughly where a flick would coast to, like SwiftUI's predicted end.
            ended(dx, pan.velocity(in: pan.view).x * 0.2)
        default: break
        }
    }

    /// Lets the pan start only when the finger moves mostly sideways.
    final class Judge: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y) * 1.2
        }
    }
}
