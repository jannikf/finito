import AppKit
import CloudKit
import ServiceManagement
import SwiftUI

@main
struct FinitoMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // A standard macOS menu. The icon is Gazza's head, drawn as a template image so it
        // follows the menu bar's light and dark appearance like the system's own icons.
        MenuBarExtra {
            Button("Show Finito") { appDelegate.panel.toggle() }
            Button("Settings…") { appDelegate.showSettings() }
                .keyboardShortcut(",")
            #if DIRECT_DISTRIBUTION
            Button(String(localized: "Check for Updates…")) { Updater.shared.check(userInitiated: true) }
            #endif
            Divider()
            Button("Quit Finito") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            #if DEBUG
            HStack {
                Image("MenuBarIcon")
                Text(verbatim: "Dev")
            }
            .accessibilityLabel(Text(verbatim: "Finito Dev"))
            #else
            Image("MenuBarIcon")
                .accessibilityLabel("Finito")
            #endif
        }
        .menuBarExtraStyle(.menu)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: FinitoStore
    let sync: CloudSync?
    /// Apple Reminders on Today, if the user turns it on in Settings.
    let reminders: ReminderBridge?
    let panel: PanelController
    private var edge: EdgeWatcher?
    private var hotKey: GlobalHotKey?
    private lazy var capture = QuickCaptureController(store: store, sync: sync)

    override init() {
        UserDefaults.standard.register(defaults: [SettingsKey.sound: true, SettingsKey.edgeDelay: 0.35,
                                                  SettingsKey.autoUpdate: true])
        UserDefaults.standard.register(defaults: Feature.registeredDefaults)
        store = FinitoStore.forLaunch()
        sync = Launch.isEphemeral ? nil : CloudSync(store: store)
        reminders = Launch.isEphemeral ? nil : ReminderBridge(store: store)
        panel = PanelController(store: store, sync: sync, reminders: reminders)
        IntentServices.register(store: store, sync: sync, reminders: reminders)
        super.init()
    }

    func applicationWillTerminate(_ notification: Notification) {
        FinitoPersistence.flush()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppAppearance.current.apply()
        guard !Launch.isTesting else { return }
        let isDemo = Launch.isDemo
        if !isDemo {
            NSApp.registerForRemoteNotifications()
            sync?.start()
            store.refreshDay()
            // A task ticked off in the widget is filed as soon as the widget says so.
            WidgetTickListener.start { [weak self] in self?.store.applyWidgetTicks(); self?.store.applySharedTasks() }
        }

        let edge = EdgeWatcher { [weak self] screen in
            guard !InstalledFinito.isRunning else { return }
            self?.panel.show(on: screen)
        }
        panel.onShow = { [weak self] in
            guard let self else { return }
            self.edge?.isPaused = true
            self.store.refreshDay()
            self.reminders?.refreshSoon()
            Task { await self.sync?.fetchNow() }
        }
        panel.onHide = { [weak self] in
            self?.edge?.isPaused = false
            self?.edge?.disarm()
            Task { await self?.sync?.sendNow() }
        }
        edge.start()
        self.edge = edge
        startQuickCapture()

        if !isDemo {
            enableLaunchAtLoginOnFirstRun()
            #if DIRECT_DISTRIBUTION
            Updater.shared.start()
            #endif
        }

        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.refreshDay() }
        }

        if Launch.has(.showPanel), let screen = NSScreen.main ?? NSScreen.screens.first {
            panel.show(on: screen, autoHide: !isDemo)
        }
        #if DIRECT_DISTRIBUTION
        Updater.shared.previewIfAsked()
        #endif
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let sync else { return .terminateNow }
        // Give pending edits up to 3 seconds to reach iCloud before quitting. Whichever comes
        // first quits; a send that hangs can't keep the app open.
        let quit = QuitOnce(sender)
        Task { await sync.sendNow(); quit.now() }
        Task { try? await Task.sleep(for: .seconds(3)); quit.now() }
        return .terminateLater
    }

    func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        Task { await sync?.fetchNow() }
    }

    /// An invitation to a shared list was opened: join it, and show Today with it.
    func application(_ application: NSApplication, userDidAcceptCloudKitShareWith metadata: CKShare.Metadata) {
        Task {
            await sync?.accept(metadata)
            if let screen = NSScreen.main ?? NSScreen.screens.first { panel.show(on: screen) }
        }
    }

    /// The quick-capture shortcut, kept in step with Settings. Finito Dev leaves it to an
    /// installed Finito that's running.
    private func startQuickCapture() {
        let hotKey = GlobalHotKey { [weak self] in self?.quickCapture() }
        var registered = InstalledFinito.isRunning ? .off : QuickCaptureShortcut.current
        hotKey.set(registered)
        self.hotKey = hotKey
        let update: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                let shortcut = InstalledFinito.isRunning ? .off : QuickCaptureShortcut.current
                guard shortcut != registered else { return }
                registered = shortcut
                self?.hotKey?.set(shortcut)
            }
        }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil,
                                               queue: .main, using: update)
        #if DEBUG
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main, using: update)
        }
        #endif
    }

    /// With the panel open, the new task starts there, on Today; otherwise the capture box opens
    /// (or closes, on a second press).
    func quickCapture() {
        if panel.isShown {
            panel.model.route = nil
            panel.show(on: NSScreen.main ?? NSScreen.screens[0], takeFocus: true)
        } else if capture.isShown {
            capture.hide()
        } else {
            capture.show()
        }
    }

    func showSettings() {
        let p = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main ?? NSScreen.screens[0]
        panel.show(on: screen, route: .settings, takeFocus: true)
    }

    /// A side panel is only useful if it's always there, so start at login by default.
    /// The toggle lives in Settings.
    private func enableLaunchAtLoginOnFirstRun() {
        #if !DEBUG
        let key = "didSetUpLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        try? SMAppService.mainApp.register()
        #endif
    }
}

/// Debug builds are a separate app, Finito Dev. While an installed Finito is running, the screen
/// edge and the quick-capture shortcut stay with that one.
private enum InstalledFinito {
    static var isRunning: Bool {
        #if DEBUG
        !NSRunningApplication.runningApplications(withBundleIdentifier: "app.finito.Finito.mac").isEmpty
        #else
        false
        #endif
    }
}

/// Answers a deferred quit exactly once.
@MainActor
private final class QuitOnce {
    private let app: NSApplication
    private var done = false
    init(_ app: NSApplication) { self.app = app }
    func now() {
        guard !done else { return }
        done = true
        app.reply(toApplicationShouldTerminate: true)
    }
}
