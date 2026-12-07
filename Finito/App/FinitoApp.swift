import SwiftUI
import UIKit

final class FinitoAppDelegate: NSObject, UIApplicationDelegate {
    @MainActor static var onRemoteNotification: (() async -> Void)?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // CloudKit pushes a silent notification when another device changes something.
        if !Launch.isEphemeral {
            application.registerForRemoteNotifications()
        }
        return true
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        await Self.onRemoteNotification?()
        return .newData
    }
}

@main
struct FinitoApp: App {
    @UIApplicationDelegateAdaptor(FinitoAppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    @State private var store: FinitoStore
    @State private var sync: CloudSync?
    /// Apple Reminders on Today, if the user turns it on in Settings.
    @State private var reminders: ReminderBridge?
    @AppStorage(FinitoOnboarding.seenKey) private var hasSeenOnboarding = false
    @State private var showOnboarding = false
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue

    init() {
        UserDefaults.standard.register(defaults: [SettingsKey.sound: true, SettingsKey.haptics: true])
        let store = FinitoStore.forLaunch()
        if Launch.isEphemeral {
            IntentServices.register(store: store, sync: nil)
            _store = State(initialValue: store)
            _sync = State(initialValue: nil)
            _reminders = State(initialValue: nil)
        } else {
            let sync = CloudSync(store: store)
            sync.start()
            store.refreshDay()
            WidgetTickListener.start { store.applyWidgetTicks(); store.applySharedTasks() }
            FinitoAppDelegate.onRemoteNotification = { await sync.fetchNow() }
            let reminders = ReminderBridge(store: store)
            IntentServices.register(store: store, sync: sync, reminders: reminders)
            UpNextActivity.start(store: store, sync: sync)
            _store = State(initialValue: store)
            _sync = State(initialValue: sync)
            _reminders = State(initialValue: reminders)
        }
    }

    var body: some Scene {
        WindowGroup {
            TodayView()
                .environment(store)
                .environment(sync)
                .environment(reminders)
                .tint(Theme.accent)
                .font(Theme.text(17, .regular))
                .onAppear { AppAppearance.current.apply() }
                .onChange(of: appearance) { _, _ in AppAppearance.current.apply() }
                .task {
                    if Launch.isEphemeral {
                        showOnboarding = Launch.has(.onboarding)
                    } else if !hasSeenOnboarding {
                        if store.tasks.isEmpty && store.filed.isEmpty {
                            showOnboarding = true
                        } else {
                            hasSeenOnboarding = true
                        }
                    }
                }
                .fullScreenCover(isPresented: $showOnboarding, onDismiss: markOnboardingSeen) {
                    FinitoOnboarding {
                        markOnboardingSeen()
                        showOnboarding = false
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                reminders?.recheckAccess()
                reminders?.refreshSoon()
                UpNextActivity.shared?.refresh()
                Task { await sync?.fetchNow() }
            case .background:
                FinitoPersistence.flush()
                Task { await sync?.sendNow() }
            default: break
            }
        }
    }

    private func markOnboardingSeen() {
        if !Launch.isEphemeral { hasSeenOnboarding = true }
    }
}
