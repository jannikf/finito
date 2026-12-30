import ActivityKit
import Foundation
import Observation

/// Keeps the focus timer's Live Activity in step while it's turned on in Settings: started
/// as a focus starts (or as the app comes forward during one), updated as it's paused,
/// extended or renamed, and gone as soon as the focus ends. With no focus running, Finito
/// stays out of the Dynamic Island.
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
        let running = Activity<UpNextAttributes>.activities
        guard Self.isOn, ActivityAuthorizationInfo().areActivitiesEnabled,
              let state = currentState else {
            end(running, with: nil)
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

    /// The focus that's running, if one is.
    private var currentState: UpNextAttributes.ContentState? {
        guard let session = FocusTimer.shared.session else { return nil }
        return .init(taskID: session.taskID, title: session.title,
                     remaining: store.tasks.filter { $0.id != session.taskID }.count,
                     focusEnd: session.end, pausedLeft: session.pausedLeft)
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
        if FocusTimer.shared.isFocusing(on: id) { FocusTimer.shared.stop() }
        guard store.task(id) != nil else { refresh(); return }
        store.file(id)
        FinitoPersistence.flush()
        refresh()
        await sync?.sendNow()
    }

    /// Hears the focus start, pause, stretch or stop, and the list grow or shrink.
    private func watch() {
        withObservationTracking {
            _ = FocusTimer.shared.session
            _ = store.tasks.count
        } onChange: {
            Task { @MainActor [weak self] in
                self?.refresh()
                self?.watch()
            }
        }
    }
}
