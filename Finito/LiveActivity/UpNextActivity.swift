import ActivityKit
import Foundation
import Observation

/// Keeps the Up Next Live Activity in step with today's list while it's turned on in
/// Settings: started as the app comes forward with something to do, updated as the list
/// changes, and ended, with a last "all done", once the list is empty.
@MainActor
final class UpNextActivity {
    static private(set) var shared: UpNextActivity?

    private let store: FinitoStore
    private let sync: CloudSync?

    private init(store: FinitoStore, sync: CloudSync?) {
        self.store = store
        self.sync = sync
    }

    static func start(store: FinitoStore, sync: CloudSync?) {
        let activity = UpNextActivity(store: store, sync: sync)
        shared = activity
        LiveTaskFinisher.finish = { [weak activity] id in await activity?.finish(id) }
        activity.watch()
        activity.refresh()
    }

    static var isOn: Bool { UserDefaults.standard.bool(forKey: SettingsKey.upNextLiveActivity) }

    /// Whether this device shows Live Activities and they're allowed for Finito.
    static var isAvailable: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// Brings the activity up to date: call as the app comes forward, when only then may
    /// one be started, and when the setting changes.
    func refresh() {
        let state = currentState
        let running = Activity<UpNextAttributes>.activities
        guard Self.isOn, ActivityAuthorizationInfo().areActivitiesEnabled else {
            end(running, with: nil)
            return
        }
        guard state.taskID != nil else {
            end(running, with: state)
            return
        }
        if let activity = running.first {
            guard activity.content.state != state else { return }
            let id = activity.id
            Task.detached {
                await Self.running(id)?.update(ActivityContent(state: state, staleDate: nil))
            }
            end(Array(running.dropFirst()), with: nil)
        } else {
            _ = try? Activity.request(attributes: UpNextAttributes(),
                                      content: ActivityContent(state: state, staleDate: nil))
        }
    }

    private var currentState: UpNextAttributes.ContentState {
        guard let first = store.tasks.first else {
            return .init(taskID: nil, title: String(localized: "All done today"), remaining: 0)
        }
        return .init(taskID: first.id, title: first.title, remaining: store.tasks.count - 1)
    }

    private func end(_ activities: [Activity<UpNextAttributes>], with last: UpNextAttributes.ContentState?) {
        for id in activities.map(\.id) {
            Task.detached {
                let content = last.map { ActivityContent(state: $0, staleDate: nil) }
                await Self.running(id)?.end(content, dismissalPolicy: last == nil ? .immediate : .after(.now + 60 * 30))
            }
        }
    }

    /// An activity is looked up where it's used: it can't be handed between tasks.
    nonisolated private static func running(_ id: String) -> Activity<UpNextAttributes>? {
        Activity<UpNextAttributes>.activities.first { $0.id == id }
    }

    /// The Finish button: files the task, and sends it to iCloud before the app is
    /// suspended again.
    private func finish(_ id: UUID) async {
        guard store.task(id) != nil else { refresh(); return }
        store.file(id)
        FinitoPersistence.flush()
        refresh()
        await sync?.sendNow()
    }

    /// Hears the list change: Up Next's title, or how many tasks there are.
    private func watch() {
        withObservationTracking {
            _ = store.tasks.first?.title
            _ = store.tasks.first?.id
            _ = store.tasks.count
        } onChange: {
            Task { @MainActor [weak self] in
                self?.refresh()
                self?.watch()
            }
        }
    }
}
