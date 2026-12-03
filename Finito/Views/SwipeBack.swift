import UIKit

/// The app draws its own headers and hides the navigation bar, which also turns off
/// UIKit's swipe to go back. This turns it on again for every pushed page, such as
/// All days and a past day: from the left edge, and on iOS 26 from anywhere on the page.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
        if #available(iOS 26, *) { interactiveContentPopGestureRecognizer?.delegate = self }
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1 && transitionCoordinator == nil
    }
}
