import Foundation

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

    init(id: UUID = UUID(), title: String, createdAt: Date, sortKey: Double = 0, recurrenceID: UUID? = nil) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.sortKey = sortKey
        self.recurrenceID = recurrenceID
    }

    private enum CodingKeys: String, CodingKey { case id, title, createdAt, sortKey, recurrenceID }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        // Files written before sync existed have no sortKey; the store renumbers them.
        sortKey = try c.decodeIfPresent(Double.self, forKey: .sortKey) ?? .nan
        recurrenceID = try c.decodeIfPresent(UUID.self, forKey: .recurrenceID)
    }
}

/// A completed task, shown in its dated completed-task list.
struct FiledItem: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    var filedAt: Date
}

/// A deleted task, kept in the trash until it is restored.
/// Its own record (with its own id), as a completed task is, so it syncs like one.
struct TrashedItem: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    var trashedAt: Date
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
