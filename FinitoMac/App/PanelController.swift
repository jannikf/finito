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
        /// La Stagione: a year looked back on, from All days.
        case season(Int)
        case settings
        /// Settings → Advanced: the newer features, each to turn on or off.
        case advanced
        /// Tasks planned for a later day or someday, in a sheet over Today.
        case later
        /// The focus timer for Up Next.
        case focus
    }

    var route: Route? = Launch.has(.showCompleted) ? .completedTasks : nil
    /// Where the back button of a past day goes: All days when it was opened from there.
    var dayFromAllDays = false
    var isVisible = false
    var pinned: Bool = UserDefaults.standard.bool(forKey: SettingsKey.pinned) {
        didSet { UserDefaults.standard.set(pinned, forKey: SettingsKey.pinned) }
    }
    /// True while the user is typing or editing, so the panel doesn't vanish under them.
    var holdOpen = false
    /// True while a file is being chosen (Settings → Import tasks): the open panel takes the
    /// focus, and the panel waits behind it.
    var choosingFile = false
    /// Bumped each time the panel opens, to move keyboard focus to the add field.
    var focusToken = 0
    /// Finished from the focus timer: ticked off once Today is back.
    var finishOnReturn: UUID?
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
    private var shownScreen: NSScreen?
    private var placedSide = PanelSide.current
    var onShow: () -> Void = {}
    var onHide: () -> Void = {}

    init(store: FinitoStore, sync: CloudSync?, reminders: ReminderBridge?) {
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
            .environment(reminders)
            .environment(model)
            .tint(Theme.accent)
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        panel.contentView = hosting
        // Defaults can change on any thread (the system writes some from a background queue at
        // first launch), and this class lives on the main actor: hear about it on the main queue.
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.defaultsChanged() }
        }
    }

    /// Opened on purpose (menu bar): take keyboard focus so you can type straight away.
    func toggle() {
        if isShown { hide() } else { show(on: screenUnderCursor(), takeFocus: true) }
    }

    /// `takeFocus` is false for edge reveals: the panel appears without stealing
    /// keystrokes from the app you're typing in. Clicking into it makes it key.
    func show(on screen: NSScreen, route: PanelModel.Route? = nil, takeFocus: Bool = false, autoHide: Bool = true) {
        if let route { model.route = route }
        shownScreen = screen
        let target = frame(on: screen)
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if !isShown {
            isShown = true
            model.isVisible = true
            onShow()
            panel.setFrame(reduceMotion ? target : target.offsetBy(dx: slide, dy: 0), display: false)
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

    /// The panel's place on a screen: full height, against the chosen side.
    private func frame(on screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame
        let x = PanelSide.current == .right ? visible.maxX - Self.width : visible.minX
        return NSRect(x: x, y: visible.minY, width: Self.width, height: visible.height)
    }

    /// It slides in from its own edge, and back out to it.
    private var slide: CGFloat { PanelSide.current == .right ? 40 : -40 }

    /// Moves the open panel across when the side is changed in Settings.
    private func defaultsChanged() {
        let side = PanelSide.current
        guard side != placedSide else { return }
        placedSide = side
        guard isShown, let screen = shownScreen else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(frame(on: screen), display: true)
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
        let end = reduceMotion ? panel.frame : panel.frame.offsetBy(dx: slide, dy: 0)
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
        if inside || model.pinned || model.holdOpen || model.choosingFile || NSEvent.pressedMouseButtons != 0 {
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
        if !model.pinned && !model.choosingFile && isShown { hide() }
    }

    private func screenUnderCursor() -> NSScreen {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}
