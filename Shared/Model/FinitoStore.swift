import Foundation
import Observation

/// Reads and writes tasks and history as a small JSON file. Writes happen in order on a
/// background queue, so a long history never holds up the main thread.
struct FinitoPersistence: Sendable {
    let url: URL

    private static let writer = DispatchQueue(label: "app.finito.persistence", qos: .utility)

    /// Waits for writes still in flight, e.g. before the app is suspended.
    static func flush() { writer.sync {} }

    static var directory: URL {
        var dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #if os(macOS)
        // Outside the App Sandbox (the direct-download Mac build) Application Support is
        // shared by every app, so keep Finito's files in a folder of their own.
        if ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] == nil {
            dir.appendPathComponent(Bundle.main.bundleIdentifier ?? "app.finito.Finito.mac", isDirectory: true)
        }
        #endif
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var standard: FinitoPersistence {
        FinitoPersistence(url: directory.appendingPathComponent("finito.json"))
    }

    func load() -> FinitoSnapshot? {
        Self.flush()
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(FinitoSnapshot.self, from: data)
    }

    func save(_ snapshot: FinitoSnapshot) {
        let url = url
        Self.writer.async {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            guard let data = try? encoder.encode(snapshot) else { return }
            // Readable after first unlock so iCloud changes can be saved while the phone is locked.
            try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
}

@MainActor
@Observable
final class FinitoStore {
    /// Open tasks, in the order the user wants to do them.
    private(set) var tasks: [TaskItem]
    /// Every completed task, oldest first.
    private(set) var filed: [FiledItem] { didSet { indexHistory() } }
    /// The day the app considers "today". Refreshed on foreground and at midnight.
    private(set) var today: Date { didSet { indexHistory() } }

    /// The history grouped by day, newest first. Kept up to date as `filed` and `today`
    /// change, so views can read it on every frame without regrouping years of tasks.
    private(set) var archiveDays: [ArchiveDay] = []
    /// Today's finished tasks, oldest first.
    private(set) var filedToday: [FiledItem] = []
    /// Days with finished tasks before today, newest first.
    private(set) var earlierDays: [ArchiveDay] = []
    /// Deleted tasks, newest first, until they are restored.
    private(set) var trashed: [TrashedItem]

    @ObservationIgnored private let persistence: FinitoPersistence?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored let calendar: Calendar
    /// Called after every local edit so iCloud sync can upload it.
    @ObservationIgnored var onLocalChange: (([RecordChange]) -> Void)?

    init(persistence: FinitoPersistence?,
         now: @escaping () -> Date = Date.init,
         calendar: Calendar = .current) {
        self.persistence = persistence
        self.now = now
        self.calendar = calendar
        let snapshot = persistence?.load() ?? FinitoSnapshot(tasks: [], filed: [])
        self.tasks = snapshot.tasks
        self.filed = snapshot.filed
        self.trashed = snapshot.trashed.sorted { $0.trashedAt > $1.trashedAt }
        self.today = calendar.startOfDay(for: now())
        if tasks.contains(where: { $0.sortKey.isNaN }) {
            // Older file without sort keys: keep the saved order.
            for i in tasks.indices { tasks[i].sortKey = Double(i) }
            save()
        } else {
            sortTasks()
        }
        indexHistory()
    }

    // MARK: Today

    /// Moves to a new day if one has started, and empties the trash of anything left there
    /// too long. Run as the app comes forward, once sync is listening, so purges reach iCloud.
    func refreshDay() {
        let start = calendar.startOfDay(for: now())
        if start != today { today = start }
        purgeExpiredTrash()
    }

    // MARK: Editing

    /// Adds a task at the end, or right after `anchor` when it names a task with another
    /// after it, as Return does while renaming one.
    @discardableResult
    func add(_ rawTitle: String, after anchor: UUID? = nil) -> TaskItem? {
        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        guard let anchor, let i = tasks.firstIndex(where: { $0.id == anchor }), i + 1 < tasks.count else {
            let item = TaskItem(title: title, createdAt: now(), sortKey: (tasks.last?.sortKey ?? -1) + 1)
            tasks.append(item)
            commit([.save(item.id)])
            return item
        }
        let before = tasks[i].sortKey, next = tasks[i + 1].sortKey
        var item = TaskItem(title: title, createdAt: now(), sortKey: (before + next) / 2)
        // No room left between the keys: renumber everything, as a move does.
        guard next - before > 2e-9 else {
            tasks.insert(item, at: i + 1)
            for j in tasks.indices { tasks[j].sortKey = Double(j) }
            item = tasks[i + 1]
            commit(tasks.map { .save($0.id) })
            return item
        }
        tasks.insert(item, at: i + 1)
        commit([.save(item.id)])
        return item
    }

    func rename(_ id: UUID, to rawTitle: String) {
        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let i = tasks.firstIndex(where: { $0.id == id }),
              tasks[i].title != title else { return }
        tasks[i].title = title
        commit([.save(id)])
    }

    /// Puts a removed task back; its sortKey returns it to where it was. `trashID`, from
    /// `delete(_:)`, takes it out of the trash again (Undo).
    func restore(_ task: TaskItem, trashID: UUID? = nil) {
        guard !tasks.contains(where: { $0.id == task.id }) else { return }
        tasks.append(task)
        sortTasks()
        var changes: [RecordChange] = [.save(task.id)]
        if let trashID, trashed.contains(where: { $0.id == trashID }) {
            trashed.removeAll { $0.id == trashID }
            changes.append(.delete(trashID))
        }
        commit(changes)
    }

    /// Moves the task to the trash. Returns the trash entry's id, for Undo.
    @discardableResult
    func delete(_ id: UUID) -> UUID? {
        guard let task = tasks.first(where: { $0.id == id }) else { return nil }
        tasks.removeAll { $0.id == id }
        let item = TrashedItem(id: UUID(), title: task.title, createdAt: task.createdAt, trashedAt: now())
        trashed.insert(item, at: 0)
        commit([.delete(id), .save(item.id)])
        return item.id
    }

    // MARK: Trash

    /// How long a deleted task waits in the trash before it's gone for good.
    static let trashKeepsDays = 30

    /// Permanently deletes tasks that have been in the trash for `trashKeepsDays` days.
    func purgeExpiredTrash() {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.trashKeepsDays, to: now()) else { return }
        let expired = trashed.filter { $0.trashedAt <= cutoff }.map(\.id)
        guard !expired.isEmpty else { return }
        let gone = Set(expired)
        trashed.removeAll { gone.contains($0.id) }
        commit(expired.map { .delete($0) })
    }

    /// Permanently deletes everything in the trash.
    func emptyTrash() {
        guard !trashed.isEmpty else { return }
        let ids = trashed.map(\.id)
        trashed.removeAll()
        commit(ids.map { .delete($0) })
    }

    /// Takes a task out of the trash and adds it to the end of today's list.
    @discardableResult
    func restoreFromTrash(_ id: UUID) -> TaskItem? {
        guard let i = trashed.firstIndex(where: { $0.id == id }) else { return nil }
        let item = trashed.remove(at: i)
        let task = TaskItem(title: item.title, createdAt: item.createdAt, sortKey: (tasks.last?.sortKey ?? -1) + 1)
        tasks.append(task)
        commit([.delete(item.id), .save(task.id)])
        return task
    }

    func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let movedIDs = Set(source.map { tasks[$0].id })
        var reordered = tasks
        reordered.move(fromOffsets: source, toOffset: destination)

        // Give only the moved tasks new keys, between their new neighbours.
        var changed: [UUID] = []
        for i in reordered.indices where movedIDs.contains(reordered[i].id) {
            let previous = i > 0 ? reordered[i - 1].sortKey : nil
            let next = i + 1 < reordered.count ? reordered[i + 1].sortKey : nil
            switch (previous, next) {
            case let (p?, n?): reordered[i].sortKey = (p + n) / 2
            case let (p?, nil): reordered[i].sortKey = p + 1
            case let (nil, n?): reordered[i].sortKey = n - 1
            case (nil, nil): reordered[i].sortKey = 0
            }
            changed.append(reordered[i].id)
        }
        // If keys collided or ran out of precision, renumber everything.
        let ordered = zip(reordered, reordered.dropFirst()).allSatisfy { $1.sortKey - $0.sortKey > 1e-9 }
        if !ordered {
            for i in reordered.indices { reordered[i].sortKey = Double(i) }
            changed = reordered.map(\.id)
        }
        tasks = reordered
        commit(changed.map { .save($0) })
    }

    // MARK: Filing

    @discardableResult
    func file(_ id: UUID) -> FileReceipt? {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return nil }
        let task = tasks.remove(at: index)
        let item = FiledItem(id: UUID(), title: task.title, createdAt: task.createdAt, filedAt: now())
        filed.append(item)
        commit([.delete(task.id), .save(item.id)])
        return FileReceipt(task: task, index: index, filedID: item.id)
    }

    /// Puts the task back where it was and removes its tile.
    func undo(_ receipt: FileReceipt) {
        guard let filedIndex = filed.firstIndex(where: { $0.id == receipt.filedID }) else { return }
        filed.remove(at: filedIndex)
        if !tasks.contains(where: { $0.id == receipt.task.id }) {
            tasks.append(receipt.task) // its sortKey puts it back where it was
            sortTasks()
        }
        commit([.delete(receipt.filedID), .save(receipt.task.id)])
    }

    // MARK: Sync

    func task(_ id: UUID) -> TaskItem? { tasks.first { $0.id == id } }
    func filedItem(_ id: UUID) -> FiledItem? { filed.first { $0.id == id } }
    func trashedItem(_ id: UUID) -> TrashedItem? { trashed.first { $0.id == id } }
    var allRecordIDs: [UUID] { tasks.map(\.id) + filed.map(\.id) + trashed.map(\.id) }

    /// Applies changes from iCloud. Does not echo them back to sync.
    func applyRemote(saved: [RemoteRecord], deleted: [UUID]) {
        guard !saved.isEmpty || !deleted.isEmpty else { return }
        let gone = Set(deleted)
        // Worked on copies and assigned once, so the history is regrouped once per batch.
        var tasks = self.tasks.filter { !gone.contains($0.id) }
        var filed = self.filed.filter { !gone.contains($0.id) }
        var trashed = self.trashed.filter { !gone.contains($0.id) }
        for record in saved {
            switch record {
            case .task(let t):
                if let i = tasks.firstIndex(where: { $0.id == t.id }) { tasks[i] = t } else { tasks.append(t) }
            case .filed(let f):
                // A task that was completed elsewhere: its Filed record replaces it.
                if let i = filed.firstIndex(where: { $0.id == f.id }) { filed[i] = f } else { filed.append(f) }
            case .trashed(let t):
                if let i = trashed.firstIndex(where: { $0.id == t.id }) { trashed[i] = t } else { trashed.append(t) }
            }
        }
        filed.sort { $0.filedAt < $1.filedAt }
        trashed.sort { $0.trashedAt > $1.trashedAt }
        self.tasks = tasks
        self.filed = filed
        self.trashed = trashed
        sortTasks()
        save()
    }

    // MARK: Archive

    func archiveDay(_ day: Date) -> ArchiveDay? {
        archiveDays.first { $0.day == day }
    }

    private func indexHistory() {
        let groups = Dictionary(grouping: filed) { calendar.startOfDay(for: $0.filedAt) }
        archiveDays = groups
            .map { ArchiveDay(day: $0.key, items: $0.value.sorted { $0.filedAt < $1.filedAt }) }
            .sorted { $0.day > $1.day }
        if let first = archiveDays.first, first.day == today {
            filedToday = first.items
            earlierDays = Array(archiveDays.dropFirst())
        } else {
            filedToday = []
            earlierDays = archiveDays
        }
    }

    // MARK: Persistence

    private func commit(_ changes: [RecordChange]) {
        save()
        if !changes.isEmpty { onLocalChange?(changes) }
    }

    private func sortTasks() {
        tasks.sort { a, b in
            if a.sortKey != b.sortKey { return a.sortKey < b.sortKey }
            if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
            return a.id.uuidString < b.id.uuidString
        }
    }

    private func save() {
        persistence?.save(FinitoSnapshot(tasks: tasks, filed: filed, trashed: trashed))
    }

    /// Demo content for screenshots; never written to disk.
    static func demo() -> FinitoStore {
        let store = FinitoStore(persistence: nil)
        let cal = Calendar.current
        let now = Date()
        // Launch arguments pick other states for screenshots: a crowded list, or a cleared one.
        let arguments = ProcessInfo.processInfo.arguments
        var titles = ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday", "Return library books"]
        if arguments.contains("-FinitoCrowded") {
            titles += ["Answer emails", "Book dinner", "Plan next trip", "Buy stamps", "Fix the shelf", "Call the plumber"]
        }
        // Long enough that Up Next scrolls out of sight, for dragging a task all the way up.
        if arguments.contains("-FinitoLong") { titles += (1...14).map { "Errand \($0)" } }
        if arguments.contains("-FinitoFinale") { titles = ["Return library books"] }
        if arguments.contains("-FinitoCleared") { titles = [] }
        store.tasks = titles.enumerated().map { TaskItem(title: $1, createdAt: now, sortKey: Double($0)) }
        let past: [(Int, [String])] = [
            (0, ["Water the plants", "Pay electricity bill", "Pick up dry cleaning"]),
            (1, ["Renew passport photo", "Email landlord", "Buy birthday card", "Clean the fridge"]),
            (3, ["Schedule dentist", "Back up phone"]),
            (6, ["Fix the bike tyre", "Send invoice", "Order printer ink", "Call the bank", "Meal prep"]),
            (9, ["Book train tickets", "Return parcel"]),
            (11, ["Pay rent", "Call the vet", "Tidy the desk"]),
            (14, ["Renew insurance"]),
            (18, ["Plan weekend", "Buy coffee beans", "Email Sam", "Wash the car"]),
            (23, ["Sort photos", "Change bedsheets"]),
            (31, ["Cancel gym trial", "Order glasses", "Write thank-you note"]),
            (38, ["Defrost freezer", "Fix the shelf"]),
            (44, ["File tax papers", "Book flu jab", "Clean the oven"]),
        ]
        store.filed = past.reversed().flatMap { daysAgo, titles in
            let day = cal.date(byAdding: .day, value: -daysAgo, to: now)!
            return titles.enumerated().map { i, title in
                let at = min(cal.date(bySettingHour: 9 + i * 2, minute: 15, second: 0, of: day)!, now)
                return FiledItem(id: UUID(), title: title, createdAt: at, filedAt: at)
            }
        }
        if !arguments.contains("-FinitoEmptyTrash") {
            store.trashed = [("Buy a new kettle", 0.05), ("Cancel newspaper", 1.2)].map { title, daysAgo in
                let at = now.addingTimeInterval(-daysAgo * 86_400)
                return TrashedItem(id: UUID(), title: title, createdAt: at, trashedAt: at)
            }
        }
        return store
    }
}
