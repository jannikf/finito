import Foundation
import Observation
import UserNotifications

/// A stretch of focused work on one task, timed. Kept in the defaults so it carries on if the
/// app is closed meanwhile; a notification says when it's up if the app isn't in front.
@MainActor
@Observable
final class FocusTimer {
    struct Session: Codable, Equatable, Sendable {
        var taskID: UUID
        var title: String
        /// The whole stretch, in seconds, extensions included.
        var length: TimeInterval
        /// When it ends, while running.
        var end: Date?
        /// What was left when it was paused.
        var pausedLeft: TimeInterval?

        var isPaused: Bool { pausedLeft != nil }

        func left(at now: Date) -> TimeInterval {
            max(0, pausedLeft ?? end.map { $0.timeIntervalSince(now) } ?? 0)
        }

        /// How far through it is, 0 to 1.
        func progress(at now: Date) -> Double {
            length > 0 ? min(1, max(0, 1 - left(at: now) / length)) : 1
        }
    }

    static let shared = FocusTimer()
    /// Without an estimate, a stretch is this long.
    static let defaultMinutes = 25
    static let extraMinutes = 5
    private static let key = "focusSession"
    private static let notificationID = "focusEnd"

    private(set) var session: Session? {
        didSet { persist() }
    }
    @ObservationIgnored private let defaults: UserDefaults
    /// Off in tests, which have no one to tell.
    @ObservationIgnored private let notifies: Bool

    init(defaults: UserDefaults = .standard, notifies: Bool = true) {
        self.defaults = defaults
        self.notifies = notifies
        session = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }

    func isFocusing(on id: UUID) -> Bool { session?.taskID == id }

    /// Starts a stretch on the task: as long as its estimate, or the default.
    func start(_ task: TaskItem, now: Date = Date()) {
        let minutes = task.estimate ?? Self.defaultMinutes
        let length = TimeInterval(minutes * 60)
        session = Session(taskID: task.id, title: task.title, length: length, end: now.addingTimeInterval(length))
        schedule()
    }

    func pause(now: Date = Date()) {
        guard var s = session, !s.isPaused else { return }
        s.pausedLeft = s.left(at: now)
        s.end = nil
        session = s
        unschedule()
    }

    func resume(now: Date = Date()) {
        guard var s = session, let left = s.pausedLeft else { return }
        s.end = now.addingTimeInterval(left)
        s.pausedLeft = nil
        session = s
        schedule()
    }

    /// Five more minutes, from now if it had run out.
    func extend(now: Date = Date()) {
        guard var s = session else { return }
        let extra = TimeInterval(Self.extraMinutes * 60)
        // Run out, the bar starts again from the five minutes.
        s.length = s.left(at: now) > 0 ? s.length + extra : extra
        if let left = s.pausedLeft {
            s.pausedLeft = left + extra
        } else {
            s.end = max(s.end ?? now, now).addingTimeInterval(extra)
        }
        session = s
        schedule()
    }

    func stop() {
        session = nil
        unschedule()
    }

    /// The task was renamed while focused on it.
    func retitle(_ title: String) {
        guard var s = session, s.title != title else { return }
        s.title = title
        session = s
    }

    // MARK: Saving and telling

    private func persist() {
        if let session, let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: Self.key)
        } else {
            defaults.removeObject(forKey: Self.key)
        }
    }

    private func schedule() {
        unschedule()
        guard notifies, let s = session, let end = s.end, end > Date() else { return }
        let title = s.title
        let seconds = end.timeIntervalSinceNow
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Bravo! Time’s up")
            content.body = String(localized: "Your focus on “\(title)” is done. Finished, or five more minutes?")
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))
        }
    }

    private func unschedule() {
        guard notifies else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
    }
}

extension TimeInterval {
    /// "24:59", or "1:04:59" past the hour.
    var clock: String {
        let total = Int(self.rounded(.up))
        let h = total / 3600, m = total % 3600 / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}
