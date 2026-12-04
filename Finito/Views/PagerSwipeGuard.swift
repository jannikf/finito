import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Today and Completed are pages side by side, and the pages' swipe won over a task's
/// swipe-to-remove: swiping a task left turned the page instead. While a finger is down on
/// a task, the page's swipe is switched off, so the task's own swipe gets the gesture.
/// A swipe anywhere else, on the header or Gazza, still turns the page.
struct PagerSwipeGuard: UIViewRepresentable {
    /// Told which list it found, for scrolling it in step with the keyboard.
    var handle: ListHandle? = nil

    func makeUIView(context: Context) -> Probe { Probe(handle: handle) }
    func updateUIView(_ uiView: Probe, context: Context) {}

    final class Probe: UIView {
        private var installed = false
        private let handle: ListHandle?

        init(handle: ListHandle?) {
            self.handle = handle
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            // The list and the pager are laid out after this view joins the window.
            DispatchQueue.main.async { [weak self] in self?.install() }
        }

        private func install() {
            guard !installed, let list = nearestList() else { return }
            handle?.list = list
            var view = list.superview
            while let v = view, !((v as? UIScrollView)?.isPagingEnabled ?? false) { view = v.superview }
            guard let pager = view as? UIScrollView else { return }
            installed = true
            list.addGestureRecognizer(TouchWatcher(list: list, pager: pager))
        }

        /// The list this probe sits behind: the first collection view found going outwards.
        private func nearestList() -> UICollectionView? {
            var ancestor = superview
            while let a = ancestor {
                if let list = Self.firstList(in: a) { return list }
                ancestor = a.superview
            }
            return nil
        }

        private static func firstList(in view: UIView) -> UICollectionView? {
            if let list = view as? UICollectionView, !list.isPagingEnabled { return list }
            for sub in view.subviews { if let list = firstList(in: sub) { return list } }
            return nil
        }
    }

    /// Never recognizes anything; it only watches where touches land. Making the page wait
    /// for a recognizer of its own instead stalled the task's swipe, which waits for the page.
    final class TouchWatcher: UIGestureRecognizer, UIGestureRecognizerDelegate {
        private weak var list: UICollectionView?
        private weak var pager: UIScrollView?

        init(list: UICollectionView, pager: UIScrollView) {
            self.list = list
            self.pager = pager
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesBegan = false
            delaysTouchesEnded = false
            delegate = self
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard let list, let touch = touches.first else { return }
            // Item 0 is Gazza's header; the rows below it are tasks.
            if let index = list.indexPathForItem(at: touch.location(in: list)), index.item > 0 {
                pager?.panGestureRecognizer.isEnabled = false
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }

        override func reset() {
            super.reset()
            pager?.panGestureRecognizer.isEnabled = true
        }

        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// Today is the first page and Completed the last: with nothing beyond either, a swipe
/// toward the edge shouldn't slide the whole screen and spring it back. On the Today page
/// itself, so it holds even before there is a task list (the empty workbench). It also
/// stops UIKit from moving the pages for the safe area, which they handle themselves.
struct PagerEdgesStayPut: UIViewRepresentable {
    func makeUIView(context: Context) -> Probe { Probe() }
    func updateUIView(_ uiView: Probe, context: Context) {}

    final class Probe: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            DispatchQueue.main.async { [weak self] in
                var view = self?.superview
                while let v = view, !((v as? UIScrollView)?.isPagingEnabled ?? false) { view = v.superview }
                guard let pager = view as? UIScrollView else { return }
                pager.bounces = false
                // The pager fills the screen and each page places itself with the safe
                // area; UIKit's own inset adjustment would shift the pages down on top.
                pager.contentInsetAdjustmentBehavior = .never
            }
        }
    }
}

/// The task list's own scroll view, found by `PagerSwipeGuard`.
@MainActor
final class ListHandle {
    weak var list: UICollectionView?
}

/// The keyboard's own movement, so things riding on it keep pace.
enum KeyboardMotion {
    /// The spring the keyboard slides on, as near as SwiftUI can match it.
    static let animation = Animation.interpolatingSpring(mass: 3, stiffness: 1000, damping: 500)
}
