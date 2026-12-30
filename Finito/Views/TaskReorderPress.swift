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
        /// Held at the top edge with more of the list above. Taking Up Next's place while its
        /// card is half out of sight would make the list jump back down.
        var scrollsUp = false
    }

    static var isAvailable: Bool {
        if #available(iOS 18.0, *) { true } else { false }
    }

    /// Puts the press on the list where it's available. `canBegin` gets the point on screen and
    /// says whether there's a task there to lift.
    struct Attach: ViewModifier {
        var canBegin: (CGPoint) -> Bool
        var onPress: (Phase, Carry) -> Void

        func body(content: Content) -> some View {
            if #available(iOS 18.0, *) {
                content.gesture(Recognizer(canBegin: canBegin, onPress: onPress))
            } else {
                content
            }
        }
    }

    @available(iOS 18.0, *)
    struct Recognizer: UIGestureRecognizerRepresentable {
        var canBegin: (CGPoint) -> Bool
        var onPress: (Phase, Carry) -> Void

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

    /// What's under an open task menu: a tap or a swipe closes the menu, and holding a task lifts
    /// it, as the list's own press would. All in UIKit, so the hold can't lose to the tap: the
    /// tap and the swipe wait for the hold to fail first.
    struct Backdrop: UIViewRepresentable {
        var canBegin: (CGPoint) -> Bool
        var onPress: (Phase, Carry) -> Void
        var onDismiss: () -> Void

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.backgroundColor = .clear
            let coordinator = context.coordinator
            let press = UILongPressGestureRecognizer(target: coordinator.carrier, action: #selector(Carrier.pressed(_:)))
            press.minimumPressDuration = 0.35
            press.allowableMovement = 8
            press.delegate = coordinator.carrier
            coordinator.carrier.listUnderFinger = true
            let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.dismiss(_:)))
            tap.require(toFail: press)
            let pan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.dismiss(_:)))
            pan.require(toFail: press)
            [press, tap, pan].forEach(view.addGestureRecognizer)
            return view
        }

        func updateUIView(_ view: UIView, context: Context) {
            let coordinator = context.coordinator
            coordinator.onDismiss = onDismiss
            // Held still where there's no task to lift: that closes the menu too.
            coordinator.carrier.canBegin = { [canBegin, onDismiss] point in
                if canBegin(point) { return true }
                onDismiss()
                return false
            }
            coordinator.carrier.onPress = onPress
        }

        @MainActor
        final class Coordinator: NSObject {
            let carrier = Carrier()
            var onDismiss: () -> Void = {}

            @objc func dismiss(_ gesture: UIGestureRecognizer) {
                if gesture.state == .ended || gesture.state == .began { onDismiss() }
            }
        }
    }

    /// Carries a lifted task: passes the finger on, and scrolls the list while the finger rests
    /// near its top or bottom edge.
    @MainActor
    final class Carrier: NSObject, UIGestureRecognizerDelegate {
        var canBegin: (CGPoint) -> Bool = { _ in false }
        var onPress: (Phase, Carry) -> Void = { _, _ in }

        /// How close to an edge the finger starts the list scrolling, and how fast it goes
        /// with the finger right at the edge.
        static let edge: CGFloat = 72
        static let topSpeed: CGFloat = 900

        /// Pressed on something laid over the list (an open menu's backdrop): the list is the
        /// scroll view under the finger, not one around the press.
        var listUnderFinger = false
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
            if listUnderFinger {
                scrollView = press.view?.window.flatMap { window in
                    Self.list(at: press.location(in: window), in: window, window: window)
                }
            } else {
                // The list is the nearest scroll view around the finger (the pages are another).
                var view = press.view.flatMap { $0.hitTest(press.location(in: $0), with: nil) }
                while let v = view, !(v is UIScrollView) { view = v.superview }
                scrollView = view as? UIScrollView
            }
            onPress(.began, carry)
            let link = CADisplayLink(target: self, selector: #selector(step))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        /// A press made in UIKit rather than through SwiftUI, on screen like the rows' frames.
        @objc func pressed(_ press: UILongPressGestureRecognizer) {
            let point = press.location(in: nil)
            switch press.state {
            case .began: begin(press, at: point)
            case .changed: move(to: point)
            case .ended, .cancelled, .failed: end(at: point)
            default: break
            }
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

        /// The innermost scroll view on show at `point` (in the window), leaving out text views:
        /// the list, inside the pages.
        private static func list(at point: CGPoint, in view: UIView, window: UIWindow) -> UIScrollView? {
            guard !view.isHidden, view.alpha > 0.01 else { return nil }
            for sub in view.subviews.reversed() {
                if let found = list(at: point, in: sub, window: window) { return found }
            }
            if let scroll = view as? UIScrollView, !(scroll is UITextView),
               scroll.convert(scroll.bounds, to: window).contains(point) {
                return scroll
            }
            return nil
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
            var scrollsUp = false
            if let list = scrollView {
                let visible = list.convert(list.bounds, to: nil)
                if aim < visible.minY + Self.edge, list.contentOffset.y > Self.lowest(list) + 0.5 {
                    aim = visible.minY + Self.edge
                    scrollsUp = true
                } else if aim > visible.maxY - Self.edge, list.contentOffset.y < Self.highest(list) - 0.5 {
                    aim = visible.maxY - Self.edge
                }
            }
            return Carry(point: point, aimY: aim, scroll: offset, scrollsUp: scrollsUp)
        }

        @objc private func step(_ link: CADisplayLink) {
            guard let list = scrollView, list.window != nil else { return }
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
