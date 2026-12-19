import Foundation
import Observation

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
    /// Tasks that come back on a schedule.
    private(set) var recurrences: [Recurrence]
    /// Tasks that aren't for today: for a later day, or someday. Not on today's list.
    private(set) var later: [TaskItem]
    /// The days ("yyyy-MM-dd") whose list was cleared: kept on this device, and noted here too
    /// when another device's ticks clear it.
    private(set) var clearedDays: Set<String>
    /// The shared list this user started or joined, if any: tasks can be put on it.
    private(set) var sharedList: ListZone?

    @ObservationIgnored private let persistence: FinitoPersistence?
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored let calendar: Calendar
    /// Called after every local edit so iCloud sync can upload it.
    @ObservationIgnored var onLocalChange: (([RecordChange]) -> Void)?
    /// Called when a task that came from Apple Reminders is renamed or reopened here, so the
    /// reminder is too.
    @ObservationIgnored var onReminderEdit: ((ReminderEdit) -> Void)?
    /// Called when a task is typed or imported here (not when one arrives from iCloud), so
    /// it can go to Reminders too.
    @ObservationIgnored var onTaskAdded: ((UUID) -> Void)?

    /// `snapshot` starts the store with given content instead of what `persistence` loads.
    init(persistence: FinitoPersistence?,
         snapshot: FinitoSnapshot? = nil,
         now: @escaping () -> Date = Date.init,
         calendar: Calendar = .current) {
        self.persistence = persistence
        self.now = now
        self.calendar = calendar
        let snapshot = snapshot ?? persistence?.load() ?? FinitoSnapshot(tasks: [], filed: [])
        self.tasks = snapshot.tasks
        self.filed = snapshot.filed
        self.trashed = snapshot.trashed.sorted { $0.trashedAt > $1.trashedAt }
        self.recurrences = snapshot.recurrences
        self.later = snapshot.later
        self.clearedDays = Set(snapshot.clearedDays)
        self.sharedList = snapshot.sharedList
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
        applyWidgetTicks()
        applySharedTasks()
        let start = calendar.startOfDay(for: now())
        if start != today { today = start }
        purgeExpiredTrash()
        // A repeating task planned for its first day arrives first, so no copy joins it.
        bringDueTasks()
        addDueCopies()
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
            onTaskAdded?(item.id)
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
            onTaskAdded?(item.id)
            return item
        }
        tasks.insert(item, at: i + 1)
        commit([.save(item.id)])
        onTaskAdded?(item.id)
        return item
    }

    func rename(_ id: UUID, to rawTitle: String) {
        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = later.firstIndex(where: { $0.id == id }) {
            guard !title.isEmpty, later[i].title != title else { return }
            later[i].title = title
            if let link = later[i].reminder { onReminderEdit?(.renamed(link, title)) }
            commit([.save(id)])
            return
        }
        guard !title.isEmpty, let i = tasks.firstIndex(where: { $0.id == id }),
              tasks[i].title != title else { return }
        tasks[i].title = title
        if let link = tasks[i].reminder { onReminderEdit?(.renamed(link, title)) }
        var changes: [RecordChange] = [.save(id)]
        // The copies to come take the new title too.
        if let r = tasks[i].recurrenceID, let j = recurrences.firstIndex(where: { $0.id == r }) {
            recurrences[j].title = title
            changes.append(.save(r))
        }
        commit(changes)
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
        guard let task = tasks.first(where: { $0.id == id }) ?? later.first(where: { $0.id == id }) else { return nil }
        tasks.removeAll { $0.id == id }
        later.removeAll { $0.id == id }
        let item = TrashedItem(id: UUID(), title: task.title, createdAt: task.createdAt, trashedAt: now(),
                               reminder: task.reminder)
        trashed.insert(item, at: 0)
        commit([.delete(id), .save(item.id)])
        return item.id
    }

    // MARK: Later

    /// Plans the task for a later day or someday, taking it off today's list; a day that has
    /// come (or nil) puts it back at the end of today's. A reminder's task can't go on
    /// Someday; a day moves the reminder's due date in Reminders too.
    func setPlan(_ id: UUID, to plan: TaskPlan?) {
        var plan = plan
        if let day = plan?.date(calendar: calendar), day <= today { plan = nil }
        if let i = tasks.firstIndex(where: { $0.id == id }) {
            guard let plan, !(tasks[i].reminder != nil && plan == .someday) else { return }
            var task = tasks.remove(at: i)
            task.plan = plan
            moveReminder(of: &task)
            later.append(task)
        } else if let i = later.firstIndex(where: { $0.id == id }) {
            guard later[i].plan != plan, !(later[i].reminder != nil && plan == .someday) else { return }
            if let plan {
                later[i].plan = plan
                moveReminder(of: &later[i])
            } else {
                var task = later.remove(at: i)
                task.plan = nil
                moveReminder(of: &task)
                task.sortKey = (tasks.last?.sortKey ?? -1) + 1
                tasks.append(task)
            }
        } else {
            return
        }
        commit([.save(id)])
    }

    /// Undoes planning a task off today's list: it's back where it was, and so is its
    /// reminder's due date.
    func unplan(_ original: TaskItem) {
        guard let i = later.firstIndex(where: { $0.id == original.id }) else { return }
        var task = later.remove(at: i)
        task.plan = nil
        if let now = task.reminder, let old = original.reminder, now != old {
            task.reminder = old
            onReminderEdit?(.planned(now, old))
        }
        task.sortKey = original.sortKey
        tasks.append(task)
        sortTasks()
        commit([.save(task.id)])
    }

    /// A reminder's task planned for another day: its link follows, and Reminders hears it.
    private func moveReminder(of task: inout TaskItem) {
        guard let old = task.reminder else { return }
        let day = task.plan?.storedValue ?? TaskPlan.on(today, calendar: calendar).storedValue
        let new = ReminderLink(externalID: old.externalID, dueDay: day)
        guard new != old else { return }
        task.reminder = new
        onReminderEdit?(.planned(old, new))
    }

    /// A task typed here that's now a reminder too.
    func linkReminder(_ id: UUID, to link: ReminderLink) {
        if let i = tasks.firstIndex(where: { $0.id == id }) {
            tasks[i].reminder = link
        } else if let i = later.firstIndex(where: { $0.id == id }) {
            later[i].reminder = link
        } else {
            return
        }
        commit([.save(id)])
    }

    /// How long the task takes, in minutes, or nil to say nothing. On today's list or later.
    func setEstimate(_ id: UUID, minutes: Int?) {
        let minutes = minutes.flatMap { $0 > 0 ? $0 : nil }
        if let i = tasks.firstIndex(where: { $0.id == id }) {
            guard tasks[i].estimate != minutes else { return }
            tasks[i].estimate = minutes
        } else if let i = later.firstIndex(where: { $0.id == id }) {
            guard later[i].estimate != minutes else { return }
            later[i].estimate = minutes
        } else {
            return
        }
        commit([.save(id)])
    }

    /// The minutes today's open tasks add up to, counting only those with an estimate.
    var estimatedMinutes: Int { tasks.reduce(0) { $0 + ($1.estimate ?? 0) } }

    /// The task planned for later, if it is.
    func laterTask(_ id: UUID) -> TaskItem? { later.first { $0.id == id } }

    /// Tasks planned for a day, soonest first.
    var scheduled: [TaskItem] {
        var dated: [(task: TaskItem, day: Date)] = []
        for task in later {
            if let day = task.plan?.date(calendar: calendar) { dated.append((task, day)) }
        }
        dated.sort { a, b in a.day != b.day ? a.day < b.day : a.task.createdAt < b.task.createdAt }
        return dated.map(\.task)
    }

    /// The Someday shelf, oldest first.
    var someday: [TaskItem] {
        later.filter { $0.plan == .someday }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Moves the tasks whose day has come to the end of today's list, soonest first. Every
    /// device does the same, so iCloud hears the same change from each.
    func bringDueTasks() {
        let due = scheduled.filter { ($0.plan?.date(calendar: calendar) ?? .distantFuture) <= today }
        guard !due.isEmpty else { return }
        let ids = Set(due.map(\.id))
        later.removeAll { ids.contains($0.id) }
        var key = (tasks.last?.sortKey ?? -1) + 1
        for var task in due {
            task.plan = nil
            task.sortKey = key
            key += 1
            tasks.append(task)
        }
        commit(due.map { .save($0.id) })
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
        let task = TaskItem(id: freshID(for: item.reminder), title: item.title, createdAt: item.createdAt,
                            sortKey: (tasks.last?.sortKey ?? -1) + 1, reminder: item.reminder)
        tasks.append(task)
        commit([.delete(item.id), .save(task.id)])
        return task
    }

    /// Un-completes a finished task: takes it off the Completed list and adds it to the end
    /// of today's. A new task, so its record never shares an id with the finished one.
    @discardableResult
    func reopen(_ filedID: UUID) -> TaskItem? {
        guard let i = filed.firstIndex(where: { $0.id == filedID }) else { return nil }
        let item = filed.remove(at: i)
        // Back on the shared list it was finished from, while this user is still on it.
        let task = TaskItem(id: freshID(for: item.reminder), title: item.title, createdAt: item.createdAt,
                            sortKey: (tasks.last?.sortKey ?? -1) + 1, reminder: item.reminder,
                            list: item.list.flatMap { $0 == sharedList ? $0 : nil })
        tasks.append(task)
        if let link = item.reminder { onReminderEdit?(.reopened(link)) }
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

    /// `filedID` and `date` let a tick from the widget file under the id and time it chose;
    /// `syncs` false when iCloud already has the change.
    @discardableResult
    func file(_ id: UUID, filedID: UUID = UUID(), at date: Date? = nil, syncs: Bool = true) -> FileReceipt? {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return nil }
        let task = tasks.remove(at: index)
        let item = FiledItem(id: filedID, title: task.title, createdAt: task.createdAt, filedAt: date ?? now(),
                             reminder: task.reminder, list: task.list)
        filed.append(item)
        filed.sort { $0.filedAt < $1.filedAt }
        noteClearedToday()
        commit(syncs ? [.delete(task.id), .save(item.id)] : [])
        return FileReceipt(task: task, index: index, filedID: item.id)
    }

    /// A task added elsewhere (the share sheet), at the end of the list under its own id.
    /// The extension chose a key after the last task it saw; if the list has grown since, the
    /// task gets a new one, and iCloud hears of it even if it had the first.
    func appendShared(_ item: TaskItem, syncs: Bool) {
        var item = item
        var changed = false
        if let last = tasks.last?.sortKey, item.sortKey <= last {
            item.sortKey = last + 1
            changed = true
        }
        tasks.append(item)
        commit(syncs || changed ? [.save(item.id)] : [])
    }

    /// Puts the task back where it was and removes its tile.
    func undo(_ receipt: FileReceipt) {
        guard let filedIndex = filed.firstIndex(where: { $0.id == receipt.filedID }) else { return }
        filed.remove(at: filedIndex)
        if !tasks.contains(where: { $0.id == receipt.task.id }) {
            tasks.append(receipt.task) // its sortKey puts it back where it was
            sortTasks()
        }
        // The last tick taken back: the list wasn't cleared after all.
        if let key = Self.dayKey(today, calendar: calendar), !tasks.isEmpty { clearedDays.remove(key) }
        commit([.delete(receipt.filedID), .save(receipt.task.id)])
    }

    /// A task brought back from the trash or the Completed list: a reminder's task takes its
    /// own id again, so every device agrees on it; any other gets a new one.
    private func freshID(for link: ReminderLink?) -> UUID {
        guard let link, !tasks.contains(where: { $0.id == link.taskID }) else { return UUID() }
        return link.taskID
    }

    // MARK: Apple Reminders

    /// What `ReminderBridge` found changed in Reminders, applied as one edit.
    struct ReminderChanges: Sendable {
        var add: [TaskItem] = []
        /// Completed in Reminders: filed, at the time it was completed there.
        var file: [(id: UUID, at: Date)] = []
        /// No longer shown (moved to a later day, deleted, list turned off): gone without a trace.
        var remove: [UUID] = []
        var retitle: [(id: UUID, title: String)] = []
        /// Moved to another day in Reminders: the task follows, to Later for a day to come,
        /// or to the end of Today (plan nil).
        var relink: [(id: UUID, link: ReminderLink, plan: TaskPlan?)] = []
        var isEmpty: Bool { add.isEmpty && file.isEmpty && remove.isEmpty && retitle.isEmpty && relink.isEmpty }
    }

    func applyReminderChanges(_ c: ReminderChanges) {
        guard !c.isEmpty else { return }
        var changes: [RecordChange] = []
        for (id, title) in c.retitle where !title.isEmpty {
            if let i = tasks.firstIndex(where: { $0.id == id }), tasks[i].title != title {
                tasks[i].title = title
            } else if let i = later.firstIndex(where: { $0.id == id }), later[i].title != title {
                later[i].title = title
            } else {
                continue
            }
            changes.append(.save(id))
        }
        for (id, link, plan) in c.relink {
            var task: TaskItem
            if let i = tasks.firstIndex(where: { $0.id == id }) {
                task = tasks.remove(at: i)
            } else if let i = later.firstIndex(where: { $0.id == id }) {
                task = later.remove(at: i)
            } else {
                continue
            }
            let wasToday = task.plan == nil
            task.reminder = link
            task.plan = plan
            if plan != nil {
                later.append(task)
            } else {
                if !wasToday { task.sortKey = (tasks.last?.sortKey ?? -1) + 1 }
                tasks.append(task)
                sortTasks()
            }
            changes.append(.save(id))
        }
        for (id, date) in c.file {
            let task: TaskItem
            if let i = tasks.firstIndex(where: { $0.id == id }) {
                task = tasks.remove(at: i)
            } else if let i = later.firstIndex(where: { $0.id == id }) {
                task = later.remove(at: i)
            } else {
                continue
            }
            let item = FiledItem(id: task.reminder?.filedID ?? UUID(), title: task.title, createdAt: task.createdAt,
                                 filedAt: min(date, now()), reminder: task.reminder)
            filed.removeAll { $0.id == item.id }
            filed.append(item)
            changes += [.delete(id), .save(item.id)]
        }
        if !c.file.isEmpty { filed.sort { $0.filedAt < $1.filedAt } }
        let gone = Set(c.remove)
        let removed = (tasks + later).filter { gone.contains($0.id) }.map(\.id)
        tasks.removeAll { gone.contains($0.id) }
        later.removeAll { gone.contains($0.id) }
        changes += removed.map { .delete($0) }
        var nextKey = (tasks.last?.sortKey ?? -1) + 1
        for var task in c.add where !tasks.contains(where: { $0.id == task.id }) {
            task.sortKey = nextKey
            nextKey += 1
            tasks.append(task)
            changes.append(.save(task.id))
        }
        commit(changes)
    }

    // MARK: Repeats
    // The rules are in FinitoStore+Repeats.swift; these write the stored lists.

    func updateRecurrence(_ id: UUID, _ change: (inout Recurrence) -> Void) {
        guard let i = recurrences.firstIndex(where: { $0.id == id }) else { return }
        change(&recurrences[i])
        commit([.save(id)])
    }

    func setRecurrences(_ updated: [Recurrence], linking taskID: UUID, to recurrenceID: UUID,
                        changes: [RecordChange]) {
        recurrences = updated
        if let i = tasks.firstIndex(where: { $0.id == taskID }) { tasks[i].recurrenceID = recurrenceID }
        commit(changes)
    }

    func unlinkRecurrence(_ recurrenceID: UUID, changes: [RecordChange]) {
        recurrences.removeAll { $0.id == recurrenceID }
        for i in tasks.indices where tasks[i].recurrenceID == recurrenceID { tasks[i].recurrenceID = nil }
        commit(changes)
    }

    func appendCopies(_ copies: [TaskItem], recurrences updated: [Recurrence], changes: [RecordChange]) {
        recurrences = updated
        tasks.append(contentsOf: copies)
        commit(changes)
    }

    // MARK: Sync

    func task(_ id: UUID) -> TaskItem? { tasks.first { $0.id == id } }
    func filedItem(_ id: UUID) -> FiledItem? { filed.first { $0.id == id } }
    func trashedItem(_ id: UUID) -> TrashedItem? { trashed.first { $0.id == id } }
    func recurrence(_ id: UUID) -> Recurrence? { recurrences.first { $0.id == id } }
    /// The item with this record id, whichever kind it is.
    func syncedItem(_ id: UUID) -> (any SyncedRecord)? {
        task(id) ?? laterTask(id) ?? filedItem(id) ?? trashedItem(id) ?? recurrence(id)
    }
    var allRecordIDs: [UUID] {
        tasks.map(\.id) + later.map(\.id) + filed.map(\.id) + trashed.map(\.id) + recurrences.map(\.id)
    }

    /// Applies changes from iCloud. Does not echo them back to sync.
    func applyRemote(saved: [RemoteRecord], deleted: [UUID]) {
        guard !saved.isEmpty || !deleted.isEmpty else { return }
        let gone = Set(deleted)
        // Worked on copies and assigned once, so the history is regrouped once per batch.
        var tasks = self.tasks.filter { !gone.contains($0.id) }
        var filed = self.filed.filter { !gone.contains($0.id) }
        var trashed = self.trashed.filter { !gone.contains($0.id) }
        var recurrences = self.recurrences.filter { !gone.contains($0.id) }
        var later = self.later.filter { !gone.contains($0.id) }
        func upsert<Item: Identifiable>(_ item: Item, into items: inout [Item]) {
            if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = item } else { items.append(item) }
        }
        for record in saved {
            switch record {
            // Planned for later on another device, or brought back to today: it moves lists.
            case .task(let t) where t.plan != nil:
                tasks.removeAll { $0.id == t.id }
                upsert(t, into: &later)
            case .task(let t):
                later.removeAll { $0.id == t.id }
                upsert(t, into: &tasks)
            // A task that was completed elsewhere: its Filed record replaces it.
            case .filed(let f): upsert(f, into: &filed)
            case .trashed(let t): upsert(t, into: &trashed)
            case .recurrence(let r): upsert(r, into: &recurrences)
            }
        }
        filed.sort { $0.filedAt < $1.filedAt }
        trashed.sort { $0.trashedAt > $1.trashedAt }
        self.tasks = tasks
        self.filed = filed
        self.trashed = trashed
        self.recurrences = recurrences
        self.later = later
        sortTasks()
        noteClearedToday()
        save()
    }

    // MARK: Shared list

    /// Started or joined a shared list: tasks can be put on it from now on.
    func joinSharedList(_ zone: ListZone) {
        guard sharedList != zone else { return }
        // Only one at a time: what came from another one goes.
        if let old = sharedList { forgetList(old) }
        sharedList = zone
        save()
    }

    /// Stopped sharing or left: the shared tasks go from this device (not from iCloud: the
    /// others keep theirs), and nothing more can be put on it.
    func leaveSharedList() {
        guard let zone = sharedList else { return }
        sharedList = nil
        forgetList(zone)
    }

    /// The owner stops sharing: what's on the shared list comes back to their own, as new
    /// records there (the shared zone, with the old ones, is about to go).
    func bringHomeSharedList() {
        guard let zone = sharedList else { return }
        var changes: [RecordChange] = []
        for i in tasks.indices where tasks[i].list == zone {
            tasks[i].id = UUID()
            tasks[i].list = nil
            changes.append(.save(tasks[i].id))
        }
        for i in later.indices where later[i].list == zone {
            later[i].id = UUID()
            later[i].list = nil
            changes.append(.save(later[i].id))
        }
        for i in filed.indices where filed[i].list == zone {
            filed[i].id = UUID()
            filed[i].list = nil
            changes.append(.save(filed[i].id))
        }
        commit(changes)
    }

    /// Takes everything from the zone off this device, quietly.
    func forgetList(_ zone: ListZone) {
        tasks.removeAll { $0.list == zone }
        later.removeAll { $0.list == zone }
        filed.removeAll { $0.list == zone }
        save()
    }

    /// Puts the task on the shared list, or takes it back to the user's own. A record can't
    /// move between zones, so it goes as a new task, in the same place. Not a repeating task
    /// or one from Reminders: those belong to this user's own list. Returns the new id.
    @discardableResult
    func setShared(_ id: UUID, _ shared: Bool) -> UUID? {
        let target = shared ? sharedList : nil
        if shared, target == nil { return nil }
        if let i = tasks.firstIndex(where: { $0.id == id }) {
            guard tasks[i].list != target, tasks[i].reminder == nil, tasks[i].recurrenceID == nil else { return nil }
            var moved = tasks[i]
            moved.id = UUID()
            moved.list = target
            tasks[i] = moved
            commit([.delete(id), .save(moved.id)])
            return moved.id
        }
        if let i = later.firstIndex(where: { $0.id == id }) {
            guard later[i].list != target, later[i].reminder == nil, later[i].recurrenceID == nil else { return nil }
            var moved = later[i]
            moved.id = UUID()
            moved.list = target
            later[i] = moved
            commit([.delete(id), .save(moved.id)])
            return moved.id
        }
        return nil
    }

    /// Whether the task can go on the shared list (or come off it).
    func canShare(_ id: UUID) -> Bool {
        guard sharedList != nil, let task = task(id) ?? laterTask(id) else { return false }
        return task.reminder == nil && task.recurrenceID == nil
    }

    /// Where a record lives, for sync: the shared list's zone, or nil for the user's own.
    func listZone(of id: UUID) -> ListZone? {
        task(id)?.list ?? laterTask(id)?.list ?? filedItem(id)?.list
    }

    // MARK: Encores

    /// Today's list is empty and something on it was finished: an encore for today.
    private func noteClearedToday() {
        guard tasks.isEmpty, !filedToday.isEmpty, let key = Self.dayKey(today, calendar: calendar) else { return }
        clearedDays.insert(key)
    }

    static func dayKey(_ date: Date, calendar: Calendar) -> String? {
        if case .day(let key) = TaskPlan.on(date, calendar: calendar) { return key }
        return nil
    }

    /// Days in a row with the list cleared, up to today. Today not cleared yet doesn't break
    /// the run: it counts back from yesterday until the day is over.
    var encores: Int {
        var day = today
        if let key = Self.dayKey(day, calendar: calendar), !clearedDays.contains(key) {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var count = 0
        while let key = Self.dayKey(day, calendar: calendar), clearedDays.contains(key) {
            count += 1
            guard let before = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = before
        }
        return count
    }

    /// The longest run of cleared days there has been.
    var longestEncores: Int {
        let days = clearedDays.compactMap { TaskPlan(storedValue: $0)?.date(calendar: calendar) }.sorted()
        var best = 0, run = 0
        var last: Date?
        for day in days {
            if let last, calendar.date(byAdding: .day, value: 1, to: last) == day { run += 1 } else { run = 1 }
            best = max(best, run)
            last = day
        }
        return best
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
        guard let persistence else { return }
        persistence.save(FinitoSnapshot(tasks: tasks, filed: filed, trashed: trashed, recurrences: recurrences,
                                         later: later, clearedDays: clearedDays.sorted(), sharedList: sharedList))
        WidgetRefresh.soon()
    }

    /// The store's file, if it has one (demo and test stores don't).
    var hasPersistence: Bool { persistence != nil }
}
