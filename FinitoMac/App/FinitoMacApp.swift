import AppKit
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
            Button("Check for Updates…") { Updater.shared.check(userInitiated: true) }
            #endif
            Divider()
            Button("Quit Finito") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image("MenuBarIcon")
                .accessibilityLabel("Finito")
        }
        .menuBarExtraStyle(.menu)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: FinitoStore
    let sync: CloudSync?
    let panel: PanelController
    private var edge: EdgeWatcher?

    static var isTesting: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    override init() {
        UserDefaults.standard.register(defaults: [SettingsKey.sound: true, SettingsKey.edgeDelay: 0.35,
                                                  SettingsKey.autoUpdate: true])
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-FinitoDemo") || Self.isTesting {
            let useSampleTasks = arguments.contains("-FinitoDemo") && !arguments.contains("-FinitoEmpty")
            store = useSampleTasks ? .demo() : FinitoStore(persistence: nil)
            sync = nil
        } else {
            store = FinitoStore(persistence: .standard)
            sync = CloudSync(store: store)
        }
        panel = PanelController(store: store, sync: sync)
        super.init()
    }

    func applicationWillTerminate(_ notification: Notification) {
        FinitoPersistence.flush()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppAppearance.current.apply()
        guard !Self.isTesting else { return }
        let arguments = ProcessInfo.processInfo.arguments
        let isDemo = arguments.contains("-FinitoDemo")
        if !isDemo {
            NSApp.registerForRemoteNotifications()
            sync?.start()
            store.refreshDay()
        }

        let edge = EdgeWatcher { [weak self] screen in self?.panel.show(on: screen) }
        panel.onShow = { [weak self] in
            guard let self else { return }
            self.edge?.isPaused = true
            self.store.refreshDay()
            Task { await self.sync?.fetchNow() }
        }
        panel.onHide = { [weak self] in
            self?.edge?.isPaused = false
            self?.edge?.disarm()
            Task { await self?.sync?.sendNow() }
        }
        edge.start()
        self.edge = edge

        if !isDemo {
            enableLaunchAtLoginOnFirstRun()
            #if DIRECT_DISTRIBUTION
            Updater.shared.start()
            #endif
        }

        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.refreshDay() }
        }

        if arguments.contains("-FinitoShowPanel"), let screen = NSScreen.main ?? NSScreen.screens.first {
            panel.show(on: screen, autoHide: !isDemo)
        }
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

    func showSettings() {
        let p = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(p) } ?? NSScreen.main ?? NSScreen.screens[0]
        panel.show(on: screen, route: .settings, takeFocus: true)
    }

    /// A side panel is only useful if it's always there, so start at login by default.
    /// The toggle lives in Settings.
    private func enableLaunchAtLoginOnFirstRun() {
        let key = "didSetUpLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        try? SMAppService.mainApp.register()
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
