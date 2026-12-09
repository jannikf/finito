import CloudKit
import SwiftUI
import UIKit

final class FinitoAppDelegate: NSObject, UIApplicationDelegate {
    @MainActor static var onRemoteNotification: (() async -> Void)?
    /// An invitation to a shared list was opened.
    @MainActor static var onAcceptShare: ((CKShare.Metadata) async -> Void)?

    /// The scene delegate hears an opened invitation (SwiftUI still makes the window).
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = FinitoSceneDelegate.self
        return configuration
    }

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

final class FinitoSceneDelegate: NSObject, UIWindowSceneDelegate {
    /// Opened from an invitation while the app was closed.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let metadata = connectionOptions.cloudKitShareMetadata else { return }
        Task { @MainActor in await FinitoAppDelegate.onAcceptShare?(metadata) }
    }

    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        Task { @MainActor in await FinitoAppDelegate.onAcceptShare?(cloudKitShareMetadata) }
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
        UserDefaults.standard.register(defaults: Feature.registeredDefaults)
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
            FinitoAppDelegate.onAcceptShare = { await sync.accept($0) }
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
