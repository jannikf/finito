import SwiftUI
import UIKit

final class FinitoAppDelegate: NSObject, UIApplicationDelegate {
    @MainActor static var onRemoteNotification: (() async -> Void)?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // CloudKit pushes a silent notification when another device changes something.
        if !FinitoApp.isDemoOrTesting {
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
    @AppStorage(FinitoOnboarding.seenKey) private var hasSeenOnboarding = false
    @State private var showOnboarding = false
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue

    static var isDemoOrTesting: Bool {
        let process = ProcessInfo.processInfo
        return process.arguments.contains("-FinitoDemo") || process.environment["XCTestConfigurationFilePath"] != nil
    }

    init() {
        UserDefaults.standard.register(defaults: [SettingsKey.sound: true, SettingsKey.haptics: true])
        let arguments = ProcessInfo.processInfo.arguments
        if Self.isDemoOrTesting {
            // Demo and test launches use content that is never saved or synced.
            let useSampleTasks = arguments.contains("-FinitoDemo") && !arguments.contains("-FinitoEmpty")
            _store = State(initialValue: useSampleTasks ? .demo() : FinitoStore(persistence: nil))
            _sync = State(initialValue: nil)
        } else {
            let store = FinitoStore(persistence: .standard)
            let sync = CloudSync(store: store)
            sync.start()
            store.refreshDay()
            FinitoAppDelegate.onRemoteNotification = { await sync.fetchNow() }
            _store = State(initialValue: store)
            _sync = State(initialValue: sync)
        }
    }

    var body: some Scene {
        WindowGroup {
            TodayView()
                .environment(store)
                .environment(sync)
                .tint(Theme.accent)
                .font(Theme.text(17, .regular))
                .onAppear { AppAppearance.current.apply() }
                .onChange(of: appearance) { _, _ in AppAppearance.current.apply() }
                .task {
                    if Self.isDemoOrTesting {
                        showOnboarding = ProcessInfo.processInfo.arguments.contains("-FinitoOnboarding")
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
            case .active: Task { await sync?.fetchNow() }
            case .background:
                FinitoPersistence.flush()
                Task { await sync?.sendNow() }
            default: break
            }
        }
    }

    private func markOnboardingSeen() {
        if !Self.isDemoOrTesting { hasSeenOnboarding = true }
    }
}
