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

    init(id: UUID = UUID(), title: String, createdAt: Date, sortKey: Double = 0, recurrenceID: UUID? = nil,
         reminder: ReminderLink? = nil) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.sortKey = sortKey
        self.recurrenceID = recurrenceID
        self.reminder = reminder
    }

    private enum CodingKeys: String, CodingKey { case id, title, createdAt, sortKey, recurrenceID, reminder }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        // Files written before sync existed have no sortKey; the store renumbers them.
        sortKey = try c.decodeIfPresent(Double.self, forKey: .sortKey) ?? .nan
        recurrenceID = try c.decodeIfPresent(UUID.self, forKey: .recurrenceID)
        reminder = try c.decodeIfPresent(ReminderLink.self, forKey: .reminder)
    }
}

/// A change to a task from Apple Reminders that Reminders needs to hear about.
enum ReminderEdit: Sendable {
    case renamed(ReminderLink, String)
    /// Taken off the Completed list: the reminder is open again.
    case reopened(ReminderLink)
}

/// A completed task, shown in its dated completed-task list.
struct FiledItem: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    var filedAt: Date
    /// The reminder it was, so Reminders hears it's done (from whichever device can tell it).
    var reminder: ReminderLink? = nil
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

    init(tasks: [TaskItem], filed: [FiledItem], trashed: [TrashedItem] = [], recurrences: [Recurrence] = []) {
        self.tasks = tasks
        self.filed = filed
        self.trashed = trashed
        self.recurrences = recurrences
    }

    private enum CodingKeys: String, CodingKey { case tasks, filed, trashed, recurrences }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try c.decode([TaskItem].self, forKey: .tasks)
        filed = try c.decode([FiledItem].self, forKey: .filed)
        // Files written before the trash existed have none.
        trashed = try c.decodeIfPresent([TrashedItem].self, forKey: .trashed) ?? []
        // Nor repeats, before 1.4.
        recurrences = try c.decodeIfPresent([Recurrence].self, forKey: .recurrences) ?? []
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
