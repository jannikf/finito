import AppKit
import Carbon.HIToolbox
import SwiftUI

// Quick capture: a keyboard shortcut that works in any app opens a small box at the top of the
// screen. Type a task, press Return, and it's at the end of Today; Esc puts the box away. The
// side panel stays where it is.

/// The shortcuts to choose from in Settings. A few fixed ones, rather than a recorder: each is
/// free in macOS and the common apps.
enum QuickCaptureShortcut: String, CaseIterable {
    case off
    case controlOptionSpace
    case controlOptionN

    static let fallback = QuickCaptureShortcut.controlOptionSpace

    static var current: QuickCaptureShortcut {
        UserDefaults.standard.string(forKey: SettingsKey.quickCaptureShortcut).flatMap(Self.init) ?? fallback
    }

    var title: String {
        switch self {
        case .off: String(localized: "Off")
        case .controlOptionSpace: "⌃⌥Space"
        case .controlOptionN: "⌃⌥N"
        }
    }

    /// How VoiceOver says it.
    var spokenTitle: String {
        switch self {
        case .off: String(localized: "Off")
        case .controlOptionSpace: String(localized: "Control Option Space")
        case .controlOptionN: String(localized: "Control Option N")
        }
    }

    /// The Carbon key code and modifiers, nil when off.
    fileprivate var key: (code: UInt32, modifiers: UInt32)? {
        switch self {
        case .off: nil
        case .controlOptionSpace: (UInt32(kVK_Space), UInt32(controlKey | optionKey))
        case .controlOptionN: (UInt32(kVK_ANSI_N), UInt32(controlKey | optionKey))
        }
    }
}

/// One system-wide hot key. Carbon's hot keys need no Accessibility permission and work in
/// the sandbox; the key press reaches only this app.
@MainActor
final class GlobalHotKey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private static var pressed: (() -> Void)?
    private static let signature: OSType = 0x46_4E_54_4F // "FNTO"

    init(onPress: @escaping () -> Void) {
        Self.pressed = onPress
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            // Carbon delivers hot keys on the main thread.
            MainActor.assumeIsolated { GlobalHotKey.pressed?() }
            return noErr
        }, 1, &spec, nil, &handler)
    }

    /// Registers the shortcut, replacing the one before; `.off` just removes it.
    func set(_ shortcut: QuickCaptureShortcut) {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        guard let key = shortcut.key else { return }
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        RegisterEventHotKey(key.code, key.modifiers, id, GetApplicationEventTarget(), 0, &ref)
    }
}

/// Shared between the capture box and its window.
@MainActor
@Observable
final class QuickCaptureModel {
    var text = ""
    /// Goes up each time the box opens, to put the cursor in the field.
    var focusToken = 0
    var add: (String) -> Void = { _ in }
    var close: () -> Void = {}
}

/// The box's window: a panel that takes the keyboard without bringing Finito forward, so the
/// app you were in is still in front when it goes.
final class CapturePanel: NSPanel {
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { onCancel?() }
}

@MainActor
final class QuickCaptureController: NSObject, NSWindowDelegate {
    static let size = NSSize(width: 540, height: 64)

    private let model = QuickCaptureModel()
    private let panel: CapturePanel
    private let store: FinitoStore
    private let sync: CloudSync?
    private(set) var isShown = false

    init(store: FinitoStore, sync: CloudSync?) {
        self.store = store
        self.sync = sync
        panel = CapturePanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        super.init()
        panel.isFloatingPanel = true
        panel.level = .modalPanel
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.delegate = self
        panel.onCancel = { [weak self] in self?.hide() }
        panel.setAccessibilityLabel(String(localized: "Add to Finito"))

        model.add = { [weak self] title in self?.add(title) }
        model.close = { [weak self] in self?.hide() }
        let hosting = NSHostingView(rootView: QuickCaptureView().environment(model).tint(Theme.accent))
        hosting.sizingOptions = []
        panel.contentView = hosting
    }

    func show() {
        let screen = screenUnderCursor()
        let visible = screen.visibleFrame
        let origin = NSPoint(x: visible.midX - Self.size.width / 2,
                             y: visible.maxY - visible.height * 0.22 - Self.size.height)
        let target = NSRect(origin: origin, size: Self.size)
        model.text = ""
        model.focusToken += 1
        guard !isShown else { panel.makeKey(); return }
        isShown = true
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.setFrame(reduceMotion ? target : target.offsetBy(dx: 0, dy: 10), display: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0.1 : 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard isShown else { return }
        isShown = false
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isShown else { return }
                self.panel.orderOut(nil)
            }
        }
    }

    /// Clicking into another app puts the box away; what was typed and not added is let go.
    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    private func add(_ title: String) {
        store.refreshDay()
        let understands = UserDefaults.standard.object(forKey: SettingsKey.understandPhrases) as? Bool ?? true
        guard store.addTypedAsking(title, understands: understands) != nil else { return }
        FinitoPersistence.flush()
        Task { await sync?.sendNow() }
        hide()
    }

    private func screenUnderCursor() -> NSScreen {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}

/// A paper slip with one line to type on.
struct QuickCaptureView: View {
    @Environment(QuickCaptureModel.self) private var model
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var model = model
        HStack(spacing: 12) {
            SketchCheck(size: 22)
                .opacity(0.4)
                .accessibilityHidden(true)
            TextField("Add a task to Today", text: $model.text)
                .textFieldStyle(.plain)
                .font(Theme.text(20, .medium))
                .foregroundStyle(Theme.ink)
                .focused($focused)
                .onSubmit { model.add(model.text) }
                .accessibilityIdentifier("quickCaptureField")
            Text("↩︎")
                .font(Theme.text(15, .semibold))
                .foregroundStyle(Theme.faded)
                .opacity(model.text.trimmingCharacters(in: .whitespaces).isEmpty ? 0 : 1)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sketchCard(radius: 16, fill: Theme.paper)
        .padding(2)
        .onChange(of: model.focusToken, initial: true) { _, _ in
            DispatchQueue.main.async { focused = true }
        }
    }
}
