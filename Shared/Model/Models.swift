import CryptoKit
import Foundation

/// Ties a task to an Apple Reminders reminder: which reminder, and which due day of it, so
/// each occurrence of a repeating reminder is a task of its own.
struct ReminderLink: Codable, Hashable, Sendable {
    /// `calendarItemExternalIdentifier`: the same on every device signed in to the account.
    var externalID: String
    /// "yyyy-MM-dd", or nil for a reminder without a date.
    var dueDay: String?

    /// Stored in iCloud as one string.
    var storedValue: String { "\(dueDay ?? "")|\(externalID)" }

    init(externalID: String, dueDay: String?) {
        self.externalID = externalID
        self.dueDay = dueDay
    }

    init?(storedValue: String) {
        guard let bar = storedValue.firstIndex(of: "|") else { return nil }
        let day = String(storedValue[..<bar])
        let id = String(storedValue[storedValue.index(after: bar)...])
        guard !id.isEmpty else { return nil }
        self.init(externalID: id, dueDay: day.isEmpty ? nil : day)
    }

    /// The task's id, the same on every device, so the iPhone and the Mac bringing in the same
    /// reminder make one task in iCloud, not two.
    var taskID: UUID { Self.uuid("reminder/\(storedValue)") }
    /// The id it's filed under once completed in Reminders, the same on every device too.
    var filedID: UUID { Self.uuid("reminder-done/\(storedValue)") }

    private static func uuid(_ key: String) -> UUID {
        var bytes = Array(SHA256.hash(data: Data(key.utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50  // version 5 (name-based)
        bytes[8] = (bytes[8] & 0x3F) | 0x80  // RFC 4122 variant
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

/// When a task that isn't for today is for: a later day, or someday.
enum TaskPlan: Hashable, Sendable {
    /// "yyyy-MM-dd": it joins today's list that morning.
    case day(String)
    /// On the shelf until it's brought back by hand.
    case someday

    /// Stored on disk and in iCloud as one string.
    var storedValue: String {
        switch self {
        case .day(let day): day
        case .someday: "someday"
        }
    }

    init?(storedValue: String) {
        if storedValue == "someday" { self = .someday; return }
        guard Self.components(of: storedValue) != nil else { return nil }
        self = .day(storedValue)
    }

    /// The plan for `date`'s day.
    static func on(_ date: Date, calendar: Calendar) -> TaskPlan {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return .day(String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0))
    }

    /// The start of its day, for a day plan.
    func date(calendar: Calendar) -> Date? {
        guard case .day(let day) = self, let c = Self.components(of: day) else { return nil }
        return calendar.date(from: c).map { calendar.startOfDay(for: $0) }
    }

    private static func components(of day: String) -> DateComponents? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        return DateComponents(year: parts[0], month: parts[1], day: parts[2])
    }
}

extension TaskPlan {
    /// "Tomorrow", "Friday", "12 Dec", or "Someday".
    func label(calendar: Calendar = .current, today: Date) -> String {
        guard let day = date(calendar: calendar) else { return String(localized: "Someday") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: day).day ?? 0
        switch days {
        case ...0: return String(localized: "Today")
        case 1: return String(localized: "Tomorrow")
        case 2...6: return day.formatted(.dateTime.weekday(.wide))
        default:
            let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: today)
            return sameYear ? day.formatted(.dateTime.day().month(.abbreviated))
                : day.formatted(.dateTime.day().month(.abbreviated).year())
        }
    }

    /// Next week: Monday next week, whatever day the region starts its weeks on. From a
    /// Sunday, that's the next day.
    static func nextWeek(calendar: Calendar, today: Date) -> TaskPlan {
        let start = calendar.startOfDay(for: today)
        let monday = calendar.nextDate(after: start, matching: DateComponents(weekday: 2), matchingPolicy: .nextTime)
        return .on(monday ?? start.addingTimeInterval(7 * 86_400), calendar: calendar)
    }
}

/// Postponing a task from its menu: it leaves Today and comes back on that day.
enum Postpone: CaseIterable, Sendable {
    /// Back tomorrow.
    case tomorrow
    /// Back on Monday next week; from a Sunday, that's the next day.
    case nextWeek

    /// The day it comes back.
    func plan(calendar: Calendar, today: Date) -> TaskPlan {
        let start = calendar.startOfDay(for: today)
        switch self {
        case .tomorrow:
            return .on(calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400),
                       calendar: calendar)
        case .nextWeek:
            return TaskPlan.nextWeek(calendar: calendar, today: today)
        }
    }

    /// Its choice in the menu.
    var name: String {
        switch self {
        case .tomorrow: String(localized: "Tomorrow")
        case .nextWeek: String(localized: "Next Week")
        }
    }

    /// Its VoiceOver action.
    var spoken: String {
        switch self {
        case .tomorrow: String(localized: "Postpone to tomorrow")
        case .nextWeek: String(localized: "Postpone to next week")
        }
    }

    /// On the Undo slip afterwards.
    var done: String {
        switch self {
        case .tomorrow: String(localized: "Postponed to tomorrow")
        case .nextWeek: String(localized: "Postponed to Monday")
        }
    }

    var icon: String {
        switch self {
        case .tomorrow: "sunrise"
        case .nextWeek: "calendar.badge.clock"
        }
    }
}

/// Where a task or a finished task lives in iCloud, when it's on the shared list: the
/// record zone and its owner ("__defaultOwner__" for the user's own). Nil: the user's own
/// list, private.
struct ListZone: Codable, Hashable, Sendable {
    var name: String
    var owner: String

    /// The owner's name for the user's own zones, as CloudKit has it.
    static let ownOwner = "__defaultOwner__"
    /// The shared list a user starts: a zone of their own, shared as a whole.
    static let ownShared = ListZone(name: "Shared", owner: ownOwner)

    var isOwn: Bool { owner == Self.ownOwner }
}

/// An open task on the workbench.
struct TaskItem: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    /// Position in the list. Tasks are shown in ascending order. A number rather
    /// than an array index so reorders on two devices merge cleanly through iCloud.
    var sortKey: Double
    /// The `Recurrence` this task is a copy of, if it repeats.
    var recurrenceID: UUID?
    /// The Apple Reminders reminder this task shows, if it came from there.
    var reminder: ReminderLink?
    /// Not for today: the day it's for, or someday. Such a task waits in `FinitoStore.later`.
    var plan: TaskPlan?
    /// About how long it takes, in minutes, if the user has said.
    var estimate: Int?
    /// On the shared list: its zone. Known from where the record is; not a field of it.
    var list: ListZone?

    init(id: UUID = UUID(), title: String, createdAt: Date, sortKey: Double = 0, recurrenceID: UUID? = nil,
         reminder: ReminderLink? = nil, plan: TaskPlan? = nil, estimate: Int? = nil, list: ListZone? = nil) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.sortKey = sortKey
        self.recurrenceID = recurrenceID
        self.reminder = reminder
        self.plan = plan
        self.estimate = estimate
        self.list = list
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, createdAt, sortKey, recurrenceID, reminder, plan, estimate, list
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(sortKey, forKey: .sortKey)
        try c.encodeIfPresent(recurrenceID, forKey: .recurrenceID)
        try c.encodeIfPresent(reminder, forKey: .reminder)
        try c.encodeIfPresent(plan?.storedValue, forKey: .plan)
        try c.encodeIfPresent(estimate, forKey: .estimate)
        try c.encodeIfPresent(list, forKey: .list)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        // Files written before sync existed have no sortKey; the store renumbers them.
        sortKey = try c.decodeIfPresent(Double.self, forKey: .sortKey) ?? .nan
        recurrenceID = try c.decodeIfPresent(UUID.self, forKey: .recurrenceID)
        reminder = try c.decodeIfPresent(ReminderLink.self, forKey: .reminder)
        plan = try c.decodeIfPresent(String.self, forKey: .plan).flatMap(TaskPlan.init(storedValue:))
        estimate = try c.decodeIfPresent(Int.self, forKey: .estimate)
        list = try c.decodeIfPresent(ListZone.self, forKey: .list)
    }
}

/// A change to a task from Apple Reminders that Reminders needs to hear about.
enum ReminderEdit: Sendable {
    case renamed(ReminderLink, String)
    /// Taken off the Completed list: the reminder is open again.
    case reopened(ReminderLink)
    /// Planned for another day here: the reminder is due that day (the second link's).
    case planned(ReminderLink, ReminderLink)
}

/// A completed task, shown in its dated completed-task list.
struct FiledItem: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    var filedAt: Date
    /// The reminder it was, so Reminders hears it's done (from whichever device can tell it).
    var reminder: ReminderLink? = nil
    /// Finished from the shared list: its zone, so both people see it done.
    var list: ListZone? = nil
}

/// A deleted task, kept in the trash until it is restored.
/// Its own record (with its own id), as a completed task is, so it syncs like one.
struct TrashedItem: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    var trashedAt: Date
    /// The reminder it was: it stays out of Finito, and comes back linked if restored.
    var reminder: ReminderLink? = nil
}

/// What `FinitoStore.file(_:)` hands back so the action can be undone.
struct FileReceipt: Equatable, Sendable {
    let task: TaskItem
    let index: Int
    let filedID: UUID
}

/// A day in the archive that has completed work.
struct ArchiveDay: Identifiable, Hashable, Sendable {
    let day: Date          // start of day
    let items: [FiledItem] // oldest first
    var id: Date { day }

    // A day is identified by its date; equal days always share it, so hashing it is enough.
    func hash(into hasher: inout Hasher) { hasher.combine(day) }
}

/// Everything persisted to disk.
struct FinitoSnapshot: Codable, Sendable {
    var tasks: [TaskItem]
    var filed: [FiledItem]
    var trashed: [TrashedItem] = []
    var recurrences: [Recurrence] = []
    /// Tasks for a later day or someday, kept apart so the widgets, which read `tasks`, show
    /// only today's.
    var later: [TaskItem] = []
    /// The days ("yyyy-MM-dd") whose list was cleared, for the encores.
    var clearedDays: [String] = []
    /// The shared list this user is on (started or joined), if any.
    var sharedList: ListZone?

    init(tasks: [TaskItem], filed: [FiledItem], trashed: [TrashedItem] = [], recurrences: [Recurrence] = [],
         later: [TaskItem] = [], clearedDays: [String] = [], sharedList: ListZone? = nil) {
        self.tasks = tasks
        self.filed = filed
        self.trashed = trashed
        self.recurrences = recurrences
        self.later = later
        self.clearedDays = clearedDays
        self.sharedList = sharedList
    }

    private enum CodingKeys: String, CodingKey { case tasks, filed, trashed, recurrences, later, clearedDays, sharedList }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try c.decode([TaskItem].self, forKey: .tasks)
        filed = try c.decode([FiledItem].self, forKey: .filed)
        // Files written before the trash existed have none.
        trashed = try c.decodeIfPresent([TrashedItem].self, forKey: .trashed) ?? []
        // Nor repeats, before 1.4.
        recurrences = try c.decodeIfPresent([Recurrence].self, forKey: .recurrences) ?? []
        later = try c.decodeIfPresent([TaskItem].self, forKey: .later) ?? []
        clearedDays = try c.decodeIfPresent([String].self, forKey: .clearedDays) ?? []
        sharedList = try c.decodeIfPresent(ListZone.self, forKey: .sharedList)
    }
}

/// A local edit that iCloud needs to hear about.
enum RecordChange: Equatable, Sendable {
    case save(UUID)
    case delete(UUID)
}

/// A record that arrived from iCloud.
enum RemoteRecord: Equatable, Sendable {
    case task(TaskItem)
    case filed(FiledItem)
    case trashed(TrashedItem)
    case recurrence(Recurrence)
}
