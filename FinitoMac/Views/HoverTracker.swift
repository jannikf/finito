import AppKit
import SwiftUI

/// Hover and cursor tracking that also works while Finito isn't the active app.
/// The panel slides in without taking focus, and SwiftUI's own hover and cursor
/// handling only follow the pointer reliably in the active app, so this uses an
/// AppKit tracking area with `.activeAlways`.
struct HoverTracker: NSViewRepresentable {
    var cursor: NSCursor?
    var onHover: ((Bool) -> Void)?

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.cursor = cursor
        view.onHover = onHover
        return view
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.cursor = cursor
        view.onHover = onHover
        if view.isInside {
            (cursor ?? .arrow).set()
        }
    }

    final class TrackingView: NSView {
        var cursor: NSCursor?
        var onHover: ((Bool) -> Void)?
        private(set) var isInside = false
        private var area: NSTrackingArea?

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let area { removeTrackingArea(area) }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect],
                owner: self
            )
            addTrackingArea(area)
            self.area = area
            syncWithPointer()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            syncWithPointer()
        }

        /// Clicks pass straight through to the SwiftUI content underneath.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func mouseEntered(with event: NSEvent) { setInside(true) }
        override func mouseExited(with event: NSEvent) { setInside(false) }
        override func mouseMoved(with event: NSEvent) {
            if !isInside { setInside(true) }
            cursor?.set()
        }
        override func cursorUpdate(with event: NSEvent) {
            if let cursor { cursor.set() } else { super.cursorUpdate(with: event) }
        }

        /// Layout can move the view under a still pointer (rows reordering, the panel
        /// sliding in), so re-check instead of trusting a stale enter/exit.
        private func syncWithPointer() {
            guard let window else { return }
            let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
            setInside(bounds.contains(point))
        }

        private func setInside(_ inside: Bool) {
            guard inside != isInside else { return }
            isInside = inside
            if let cursor { (inside ? cursor : NSCursor.arrow).set() }
            onHover?(inside)
        }
    }
}
