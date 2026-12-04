import SwiftUI
import UIKit

/// The hold that picks up a task to reorder it. A UIKit long press, so it plays fair with the
/// list's scrolling and the page swipe: a quick swipe still scrolls or turns the page, and only
/// a finger held still on a task lifts it. While a task is carried near the top or bottom of the
/// list, the list scrolls on by itself, so a task can reach a slot that's out of sight. SwiftUI
/// can host one from iOS 18; before that the list keeps the system's own drag.
enum TaskReorderPress {
    enum Phase { case began, moved, ended }

    /// Where a carried task is, on screen.
    struct Carry {
        /// The finger.
        var point: CGPoint
        /// Where to work out its slot from: the finger, kept off the list's edges while the
        /// list scrolls.
        var aimY: CGFloat
        /// How far the list is scrolled.
        var scroll: CGFloat
    }

    static var isAvailable: Bool {
        if #available(iOS 18.0, *) { true } else { false }
    }

    /// Puts the press on the list where it's available. `canBegin` gets the point on screen and
    /// says whether there's a task there to lift.
    struct Attach: ViewModifier {
        var canBegin: (CGPoint) -> Bool
        var onPress: (Phase, Carry) -> Void
        /// Where the list holds still under a carried task (over the eraser, say), though
        /// the finger is near its edge.
        var holdsStill: (CGPoint) -> Bool = { _ in false }

        func body(content: Content) -> some View {
            if #available(iOS 18.0, *) {
                content.gesture(Recognizer(canBegin: canBegin, onPress: onPress, holdsStill: holdsStill))
            } else {
                content
            }
        }
    }

    @available(iOS 18.0, *)
    struct Recognizer: UIGestureRecognizerRepresentable {
        var canBegin: (CGPoint) -> Bool
        var onPress: (Phase, Carry) -> Void
        var holdsStill: (CGPoint) -> Bool

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Carrier { Carrier() }

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            let press = UILongPressGestureRecognizer()
            press.minimumPressDuration = 0.35
            press.allowableMovement = 8
            press.delegate = context.coordinator
            return press
        }

        func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
            context.coordinator.canBegin = canBegin
            context.coordinator.onPress = onPress
            context.coordinator.holdsStill = holdsStill
        }

        func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
            // On screen, like the rows' frames.
            let point = context.converter.location(in: .global)
            let carrier = context.coordinator
            switch press.state {
            case .began: carrier.begin(press, at: point)
            case .changed: carrier.move(to: point)
            case .ended, .cancelled, .failed: carrier.end(at: point)
            default: break
            }
        }
    }

    /// Carries a lifted task: passes the finger on, and scrolls the list while the finger rests
    /// near its top or bottom edge.
    @MainActor
    final class Carrier: NSObject, UIGestureRecognizerDelegate {
        var canBegin: (CGPoint) -> Bool = { _ in false }
        var onPress: (Phase, Carry) -> Void = { _, _ in }
        var holdsStill: (CGPoint) -> Bool = { _ in false }

        /// How close to an edge the finger starts the list scrolling, and how fast it goes
        /// with the finger right at the edge.
        static let edge: CGFloat = 72
        static let topSpeed: CGFloat = 900

        private weak var scrollView: UIScrollView?
        private var point: CGPoint = .zero
        private var link: CADisplayLink?
        private var offset: CGFloat { scrollView?.contentOffset.y ?? 0 }

        // Only a hold on a task begins, so holding still on Gazza or a gap doesn't take the
        // touch from the list.
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            canBegin(recognizer.location(in: nil))
        }

        func begin(_ press: UILongPressGestureRecognizer, at point: CGPoint) {
            self.point = point
            // The list is the nearest scroll view around the finger (the pages are another).
            var view = press.view.flatMap { $0.hitTest(press.location(in: $0), with: nil) }
            while let v = view, !(v is UIScrollView) { view = v.superview }
            scrollView = view as? UIScrollView
            onPress(.began, carry)
            let link = CADisplayLink(target: self, selector: #selector(step))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        func move(to point: CGPoint) {
            self.point = point
            onPress(.moved, carry)
        }

        func end(at point: CGPoint) {
            link?.invalidate()
            link = nil
            onPress(.ended, carry)
            scrollView = nil
        }

        private static func lowest(_ list: UIScrollView) -> CGFloat { -list.adjustedContentInset.top }
        private static func highest(_ list: UIScrollView) -> CGFloat {
            max(lowest(list), list.contentSize.height - list.bounds.height + list.adjustedContentInset.bottom)
        }

        /// The finger, and where to aim the task's slot. While the list can still scroll toward
        /// an edge, the slot is aimed from the inner side of that edge's zone: a slot in the
        /// first visible row would make the list hold those rows still and undo the scrolling.
        private var carry: Carry {
            var aim = point.y
            if let list = scrollView {
                let visible = list.convert(list.bounds, to: nil)
                if aim < visible.minY + Self.edge, list.contentOffset.y > Self.lowest(list) + 0.5 {
                    aim = visible.minY + Self.edge
                } else if aim > visible.maxY - Self.edge, list.contentOffset.y < Self.highest(list) - 0.5 {
                    aim = visible.maxY - Self.edge
                }
            }
            return Carry(point: point, aimY: aim, scroll: offset)
        }

        @objc private func step(_ link: CADisplayLink) {
            guard let list = scrollView, list.window != nil, !holdsStill(point) else { return }
            let visible = list.convert(list.bounds, to: nil)
            // -1 at the top edge to 1 at the bottom one; 0 away from both.
            var pull: CGFloat = 0
            if point.y < visible.minY + Self.edge {
                pull = -min(1, (visible.minY + Self.edge - point.y) / Self.edge)
            } else if point.y > visible.maxY - Self.edge {
                pull = min(1, (point.y - (visible.maxY - Self.edge)) / Self.edge)
            }
            guard pull != 0 else { return }
            let seconds = min(link.targetTimestamp - link.timestamp, 1.0 / 30)
            let y = min(max(list.contentOffset.y + pull * Self.topSpeed * seconds, Self.lowest(list)), Self.highest(list))
            guard abs(y - list.contentOffset.y) > 0.01 else { return }
            list.contentOffset.y = y
            onPress(.moved, carry)
        }
    }
}
