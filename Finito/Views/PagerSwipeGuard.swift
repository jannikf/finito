import SwiftUI
import UIKit

/// Finds the task list's own scroll view, for scrolling it in step with the keyboard. (It
/// once also held the page swipe off a task, for the swipe-to-remove that has since gone.)
struct PagerSwipeGuard: UIViewRepresentable {
    /// Told which list it found.
    var handle: ListHandle? = nil

    func makeUIView(context: Context) -> Probe { Probe(handle: handle) }
    func updateUIView(_ uiView: Probe, context: Context) {}

    final class Probe: UIView {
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
            // The list is laid out after this view joins the window.
            DispatchQueue.main.async { [weak self] in
                guard let self, let list = self.nearestList() else { return }
                self.handle?.list = list
            }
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
