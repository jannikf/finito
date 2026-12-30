import AppKit
import SwiftUI

/// Tells a view when its right-click menu opens and closes, which SwiftUI's `.contextMenu`
/// doesn't: the task row is marked while its menu is open. A menu that starts tracking on a
/// right-click (or Control-click) inside this view is its menu, until that menu ends.
struct ContextMenuWatch: NSViewRepresentable {
    var onChange: (Bool) -> Void

    func makeNSView(context: Context) -> WatchView {
        let view = WatchView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: WatchView, context: Context) {
        view.onChange = onChange
    }

    final class WatchView: NSView {
        var onChange: (Bool) -> Void = { _ in }
        /// The open menu, while it's this view's.
        private var openMenu: ObjectIdentifier?
        private var observers: [NSObjectProtocol] = []

        // Only watches: clicks go to the row.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard window != nil else {
                if openMenu != nil { openMenu = nil; onChange(false) }
                return
            }
            let center = NotificationCenter.default
            observers.append(center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil,
                                                queue: .main) { [weak self] note in
                let menu = (note.object as? NSMenu).map(ObjectIdentifier.init)
                MainActor.assumeIsolated { self?.began(menu) }
            })
            observers.append(center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil,
                                                queue: .main) { [weak self] note in
                let menu = (note.object as? NSMenu).map(ObjectIdentifier.init)
                MainActor.assumeIsolated { self?.ended(menu) }
            })
        }

        private func began(_ opened: ObjectIdentifier?) {
            guard let opened, let window, let event = NSApp.currentEvent, event.window === window,
                  event.type == .rightMouseDown
                    || (event.type == .leftMouseDown && event.modifierFlags.contains(.control)),
                  bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            openMenu = opened
            onChange(true)
        }

        private func ended(_ closed: ObjectIdentifier?) {
            guard let openMenu, closed == openMenu else { return }
            self.openMenu = nil
            onChange(false)
        }
    }
}
