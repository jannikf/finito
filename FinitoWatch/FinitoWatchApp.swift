import SwiftUI
import WatchKit

/// Finito on the wrist: today's list with Up Next at the top, each task finished with a tap.
/// The watch keeps its own copy of the list in step with iCloud, as the Mac does, so it works
/// without the iPhone nearby.
@main
struct FinitoWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var store: FinitoStore
    @State private var sync: CloudSync?

    init() {
        let store = FinitoStore.forLaunch()
        let sync = Launch.isEphemeral ? nil : CloudSync(store: store)
        sync?.start()
        store.refreshDay()
        WatchAppDelegate.onRemoteNotification = { await sync?.fetchNow() }
        _store = State(initialValue: store)
        _sync = State(initialValue: sync)
    }

    var body: some Scene {
        WindowGroup {
            WatchTodayView(sync: sync)
                .environment(store)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                store.refreshDay()
                Task { await sync?.fetchNow() }
            case .background:
                FinitoPersistence.flush()
                Task { await sync?.sendNow() }
            default: break
            }
        }
    }
}

/// Hears from iCloud when the list changes on another device.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    @MainActor static var onRemoteNotification: (@MainActor () async -> Void)?

    func applicationDidFinishLaunching() {
        guard !Launch.isEphemeral else { return }
        WKApplication.shared().registerForRemoteNotifications()
    }

    func didReceiveRemoteNotification(_ userInfo: [AnyHashable: Any]) async -> WKBackgroundFetchResult {
        await Self.onRemoteNotification?()
        return .newData
    }
}
