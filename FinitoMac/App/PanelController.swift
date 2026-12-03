import AppKit
import SwiftUI

/// State shared between the panel window and its SwiftUI content.
@MainActor
@Observable
final class PanelModel {
    enum Route: Equatable {
        /// Completed tasks, with the past week under it.
        case completedTasks
        /// Every earlier day, by month.
        case allDays
        case day(Date)
        case settings
    }

    var route: Route?
    /// Where the back button of a past day goes: All days when it was opened from there.
    var dayFromAllDays = false
    var isVisible = false
    var pinned: Bool = UserDefaults.standard.bool(forKey: SettingsKey.pinned) {
        didSet { UserDefaults.standard.set(pinned, forKey: SettingsKey.pinned) }
    }
    /// True while the user is typing or editing, so the panel doesn't vanish under them.
    var holdOpen = false
    /// Bumped each time the panel opens, to move keyboard focus to the add field.
    var focusToken = 0
    var close: () -> Void = {}
}

/// A borderless panel that can take keyboard input without activating the app,
/// so the app you were in stays frontmost.
final class SidePanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) { onCancel?() }

    /// The panel opens without keyboard focus. Become key on the first click so that
    /// click lands on its target (a task to edit, the add field) instead of being
    /// spent activating the window.
    override func sendEvent(_ event: NSEvent) {
        if [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type) {
            if !isKeyWindow { makeKey() }
            endEditingIfClickIsOutsideField(event)
        }
        super.sendEvent(event)
    }

    /// Clicking anywhere outside the text field being edited ends the edit (and saves it).
    private func endEditingIfClickIsOutsideField(_ event: NSEvent) {
        guard let editor = firstResponder as? NSTextView, editor.isFieldEditor,
              let field = editor.delegate as? NSView else { return }
        let point = field.convert(event.locationInWindow, from: nil)
        if !field.bounds.contains(point) { makeFirstResponder(nil) }
    }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    static let width: CGFloat = 420

    let model = PanelModel()
    private let panel: SidePanel
    private var hideTimer: Timer?
    private var outsideSince: TimeInterval?
    private(set) var isShown = false
    var onShow: () -> Void = {}
    var onHide: () -> Void = {}

    init(store: FinitoStore, sync: CloudSync?) {
        panel = SidePanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 600),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.acceptsMouseMovedEvents = true
        panel.delegate = self
        panel.onCancel = { [weak self] in self?.hide() }
        model.close = { [weak self] in self?.hide() }

        let root = PanelRootView()
            .environment(store)
            .environment(sync)
            .environment(model)
            .tint(Theme.accent)
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        panel.contentView = hosting
    }

    /// Opened on purpose (menu bar): take keyboard focus so you can type straight away.
    func toggle() {
        if isShown { hide() } else { show(on: screenUnderCursor(), takeFocus: true) }
    }

    /// `takeFocus` is false for edge reveals: the panel appears without stealing
    /// keystrokes from the app you're typing in. Clicking into it makes it key.
    func show(on screen: NSScreen, route: PanelModel.Route? = nil, takeFocus: Bool = false, autoHide: Bool = true) {
        if let route { model.route = route }
        let visible = screen.visibleFrame
        let target = NSRect(x: visible.maxX - Self.width, y: visible.minY, width: Self.width, height: visible.height)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if !isShown {
            isShown = true
            model.isVisible = true
            onShow()
            panel.setFrame(reduceMotion ? target : target.offsetBy(dx: 40, dy: 0), display: false)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            if takeFocus { panel.makeKey() }
            NSAnimationContext.runAnimationGroup { context in
                context.duration = reduceMotion ? 0.12 : 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(target, display: true)
                panel.animator().alphaValue = 1
            }
            if takeFocus { model.focusToken += 1 }
            if autoHide { startHideWatch() }
        } else {
            panel.setFrame(target, display: true)
            if takeFocus {
                panel.makeKey()
                model.focusToken += 1
            }
        }
    }

    func hide() {
        guard isShown else { return }
        isShown = false
        model.isVisible = false
        hideTimer?.invalidate()
        hideTimer = nil
        outsideSince = nil
        model.holdOpen = false
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let end = reduceMotion ? panel.frame : panel.frame.offsetBy(dx: 40, dy: 0)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0.1 : 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(end, display: true)
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isShown else { return }
                self.panel.orderOut(nil)
                self.model.route = nil
            }
        }
        onHide()
    }

    // MARK: Auto-hide

    /// Closes the panel once the cursor has been away from it for a moment,
    /// unless it's pinned or the user is typing.
    private func startHideWatch() {
        hideTimer?.invalidate()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkCursor() }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        hideTimer = timer
    }

    private func checkCursor() {
        let inside = panel.frame.insetBy(dx: -6, dy: -6).contains(NSEvent.mouseLocation)
        if inside || model.pinned || model.holdOpen || NSEvent.pressedMouseButtons != 0 {
            outsideSince = nil
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        if let since = outsideSince {
            if now - since > 0.6 { hide() }
        } else {
            outsideSince = now
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        // Finish any edit in progress, then close unless pinned.
        panel.makeFirstResponder(nil)
        if !model.pinned && isShown { hide() }
    }

    private func screenUnderCursor() -> NSScreen {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}
