import SwiftUI
import UIKit

/// The hold that picks up a task to reorder it. A UIKit long press, so it plays fair with the
/// list's scrolling and the page swipe: a quick swipe still scrolls or turns the page, and only
/// a finger held still lifts the task. SwiftUI can host one from iOS 18; before that the list
/// keeps the system's own drag.
enum TaskReorderPress {
    enum Phase { case began, moved, ended }

    static var isAvailable: Bool {
        if #available(iOS 18.0, *) { true } else { false }
    }

    /// Puts the press on the list where it's available.
    struct Attach: ViewModifier {
        var onPress: (Phase, CGPoint) -> Void

        func body(content: Content) -> some View {
            if #available(iOS 18.0, *) {
                content.gesture(Recognizer(onPress: onPress))
            } else {
                content
            }
        }
    }

    @available(iOS 18.0, *)
    struct Recognizer: UIGestureRecognizerRepresentable {
        var onPress: (Phase, CGPoint) -> Void

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            let press = UILongPressGestureRecognizer()
            press.minimumPressDuration = 0.35
            press.allowableMovement = 8
            return press
        }

        func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
            // On screen, like the rows' frames.
            let point = context.converter.location(in: .global)
            switch press.state {
            case .began: onPress(.began, point)
            case .changed: onPress(.moved, point)
            case .ended, .cancelled, .failed: onPress(.ended, point)
            default: break
            }
        }
    }
}
