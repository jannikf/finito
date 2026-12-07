import Foundation

/// Prep tasks for today's meetings (#15): the next meeting still a while off is offered as a
/// task ("Prep for Design review"), once. Off until it's turned on in Settings → Advanced;
/// the calendar is read on this device only.
enum MeetingPrep {
    struct Meeting: Equatable, Sendable {
        /// The event and its start, so each day of a repeating meeting is offered anew.
        let key: String
        let title: String
        let start: Date
    }

    /// How long a prep task is given, and how much time it needs before the meeting.
    static let minutes = 15
    static let lead: TimeInterval = 15 * 60

    static func key(eventID: String, start: Date) -> String {
        "\(eventID)|\(Int(start.timeIntervalSince1970))"
    }

    /// The meeting to offer now: the soonest one at least `lead` away, not yet offered and
    /// answered, with no task already named after it.
    static func offer(meetings: [Meeting], tasks: [TaskItem], answered: Set<String>, now: Date) -> Meeting? {
        let titles = Set(tasks.map { $0.title.lowercased() })
        return meetings.first { m in
            !m.title.isEmpty && m.start.timeIntervalSince(now) >= lead && !answered.contains(m.key)
                && !titles.contains(where: { $0.contains(m.title.lowercased()) })
        }
    }

    static func taskTitle(for meeting: Meeting) -> String {
        String(localized: "Prep for \(meeting.title)")
    }

    // MARK: Answers

    private static let answeredKey = "meetingPrepAnswered"

    /// Meetings already offered and added or waved away, on this device.
    static var answered: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: answeredKey) ?? [])
    }

    static func answer(_ meeting: Meeting) {
        var keys = UserDefaults.standard.stringArray(forKey: answeredKey) ?? []
        keys.append(meeting.key)
        UserDefaults.standard.set(Array(keys.suffix(200)), forKey: answeredKey)
    }
}

extension FinitoStore {
    /// Adds the prep task at the end of Today, with its estimate where estimates are on.
    @discardableResult
    func addPrep(for meeting: MeetingPrep.Meeting) -> TaskItem? {
        MeetingPrep.answer(meeting)
        guard let task = add(MeetingPrep.taskTitle(for: meeting)) else { return nil }
        if Feature.estimates.isOn { setEstimate(task.id, minutes: MeetingPrep.minutes) }
        return task
    }
}
