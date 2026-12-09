import EventKit
import Foundation
import Observation
import SwiftUI

/// A Reminders list, as Settings shows it.
struct ReminderList: Identifiable, Sendable {
    let id: String
    let title: String
    let color: Color
}

/// What one reminder says, read off the EventKit object on whichever thread EventKit hands it over.
struct ReminderFacts: Sendable {
    let externalID: String
    let title: String
    let dueDay: String?
    let isCompleted: Bool
    let completionDate: Date?
    let listID: String
    let repeats: Bool

    var link: ReminderLink { ReminderLink(externalID: externalID, dueDay: dueDay) }

    init(_ r: EKReminder) {
        externalID = r.calendarItemExternalIdentifier ?? r.calendarItemIdentifier
        title = (r.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        dueDay = Self.day(of: r)
        isCompleted = r.isCompleted
        completionDate = r.completionDate
        listID = r.calendar?.calendarIdentifier ?? ""
        repeats = r.hasRecurrenceRules
    }

    static func day(of r: EKReminder) -> String? {
        guard let c = r.dueDateComponents else { return nil }
        if let y = c.year, let m = c.month, let d = c.day { return ReminderBridge.dayString(year: y, month: m, day: d) }
        guard let date = Calendar.current.date(from: c) else { return nil }
        return ReminderBridge.dayString(date)
    }
}

/// Apple Reminders on Today. Reminders from the lists the user picked that are due today, overdue
/// or undated show up as linked tasks. Ticking one off completes the reminder, renaming one renames it,
/// planning one for another day moves its due date, and completing or moving one in Reminders does
/// the same here. Deleting one here leaves the reminder alone and keeps it out of Finito. Tasks typed
/// into Finito stay Finito's own, unless Settings sends new tasks to a list: then each becomes a
/// reminder there too, once Undo has had its time.
///
/// It looks again when Reminders changes, when Finito changes (a few seconds later, once the
/// Undo slip is gone, so an undone tick never reaches Reminders) and when the app comes forward.
@MainActor
@Observable
final class ReminderBridge {
    enum Access: Equatable { case notAsked, granted, denied }

    private(set) var access: Access
    /// The user turned it on; it only works while access is granted too (`isOn`).
    private(set) var wantsOn: Bool
    private(set) var lists: [ReminderList] = []
    private(set) var selectedListIDs: Set<String>
    /// The list new tasks typed here go to as reminders; nil keeps them Finito's own.
    private(set) var saveListID: String?
    var isOn: Bool { wantsOn && access == .granted }
    /// What a Focus filter lets through while that Focus is on; nil when no filter applies.
    private(set) var focus: FocusLimit?

    /// A Focus filter's say over reminders: none at all, or only these lists (nil: the ones
    /// picked in Settings). Settings' own choice is left as it is, for when the Focus ends.
    struct FocusLimit: Codable, Equatable {
        var showsReminders = true
        var listIDs: Set<String>?
    }

    /// The lists Today shows now: Settings' choice, unless a Focus says otherwise.
    var shownListIDs: Set<String> {
        guard let focus else { return selectedListIDs }
        guard focus.showsReminders else { return [] }
        return focus.listIDs ?? selectedListIDs
    }

    @ObservationIgnored private let store: FinitoStore
    @ObservationIgnored private let eventStore = EKEventStore()
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var running = false
    @ObservationIgnored private var rerun = false
    @ObservationIgnored private var observer: (any NSObjectProtocol)?
    /// Tasks on Later whose reminder says another day, and since when. Planned on another
    /// device, the task can get here before Reminders brings the new date: it follows
    /// Reminders only once the two have disagreed for `catchUp`.
    @ObservationIgnored private var disagreeing: [UUID: Date] = [:]
    private static let catchUp: TimeInterval = 15 * 60

    private static let onKey = "remindersOn"
    private static let listsKey = "remindersLists"
    private static let saveListKey = "remindersSaveList"
    /// Tasks typed here waiting to go to Reminders, once Undo has passed. This device's own.
    private static let outboxKey = "remindersOutbox"
    /// Reminders deleted here, kept out of Finito even after the trash forgets them. This device's own.
    private static let dismissedKey = "remindersDismissed"
    /// The Focus filter in force, kept across launches: the Focus may outlast the app.
    private static let focusKey = "remindersFocusLimit"
    /// Give Undo time (the slip shows for `UndoWindow.seconds`) before a tick goes to Reminders.
    private static var settle: TimeInterval { UndoWindow.seconds + 1 }

    init(store: FinitoStore) {
        self.store = store
        access = Self.currentAccess()
        wantsOn = UserDefaults.standard.bool(forKey: Self.onKey)
        selectedListIDs = Set(UserDefaults.standard.stringArray(forKey: Self.listsKey) ?? [])
        saveListID = UserDefaults.standard.string(forKey: Self.saveListKey)
        focus = UserDefaults.standard.data(forKey: Self.focusKey).flatMap { try? JSONDecoder().decode(FocusLimit.self, from: $0) }
        store.onReminderEdit = { [weak self] edit in
            switch edit {
            case .renamed(let link, let title): self?.rename(link, to: title)
            case .reopened(let link): self?.reopen(link)
            case .planned(let old, let new): self?.move(old, to: new)
            }
        }
        store.onTaskAdded = { [weak self] id in
            guard let self, self.isOn, self.saveListID != nil else { return }
            var outbox = self.outbox
            outbox.append(id.uuidString)
            self.outbox = outbox
            self.refreshSoon(after: Self.settle)
        }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: eventStore,
                                                          queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.loadLists()
                self?.refreshSoon(after: 0.5)
            }
        }
        watchStore()
        loadLists()
        refreshSoon(after: 0.5)
    }

    // MARK: Settings

    /// The Settings toggle. Asks for access the first time; if it's refused, stays off.
    func turnOn() async {
        if access == .notAsked {
            let granted = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
                eventStore.requestFullAccessToReminders { granted, _ in cont.resume(returning: granted) }
            }
            access = granted ? .granted : Self.currentAccess()
        } else {
            access = Self.currentAccess()
        }
        guard access == .granted else {
            setWantsOn(false)
            return
        }
        setWantsOn(true)
        loadLists()
        if selectedListIDs.isEmpty, let list = eventStore.defaultCalendarForNewReminders() {
            setSelected([list.calendarIdentifier])
        }
        await refresh()
    }

    /// Off: the reminders leave Today (the reminders themselves are untouched).
    func turnOff() {
        setWantsOn(false)
        let linked = store.tasks.filter { $0.reminder != nil }.map(\.id)
        store.applyReminderChanges(.init(remove: linked))
    }

    func setList(_ id: String, shown: Bool) {
        var ids = selectedListIDs
        if shown { ids.insert(id) } else { ids.remove(id) }
        setSelected(ids)
        if !shown, saveListID == id { setSaveList(nil) }
        Task { await refresh(pruning: true) }
    }

    /// Where new tasks typed here go as reminders: one of the lists shown, or nil for none.
    /// Only tasks typed from now on; the ones already here stay Finito's own.
    func setSaveList(_ id: String?) {
        saveListID = id
        UserDefaults.standard.set(id, forKey: Self.saveListKey)
        if id == nil { outbox = [] }
    }

    /// The lists new tasks can go to: the ones shown that take new reminders.
    var saveLists: [ReminderList] {
        let writable = Set(eventStore.calendars(for: .reminder).filter(\.allowsContentModifications).map(\.calendarIdentifier))
        return lists.filter { selectedListIDs.contains($0.id) && writable.contains($0.id) }
    }

    /// A Focus came on or went off. Reminders from lists it hides leave Today; when it ends
    /// they come back.
    func setFocus(_ limit: FocusLimit?) async {
        let limit = limit == FocusLimit() ? nil : limit
        guard limit != focus else { return }
        focus = limit
        if let limit, let data = try? JSONEncoder().encode(limit) {
            UserDefaults.standard.set(data, forKey: Self.focusKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.focusKey)
        }
        await refresh(pruning: true)
    }

    /// Settings comes forward: the user may have changed access in the system's Settings.
    func recheckAccess() {
        let now = Self.currentAccess()
        guard now != access else { return }
        access = now
        loadLists()
        refreshSoon(after: 0)
    }

    private func setWantsOn(_ on: Bool) {
        wantsOn = on
        UserDefaults.standard.set(on, forKey: Self.onKey)
    }

    private func setSelected(_ ids: Set<String>) {
        selectedListIDs = ids
        UserDefaults.standard.set(Array(ids).sorted(), forKey: Self.listsKey)
    }

    private func loadLists() {
        guard access == .granted else { lists = []; return }
        lists = eventStore.calendars(for: .reminder)
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            .map { ReminderList(id: $0.calendarIdentifier, title: $0.title, color: Color(cgColor: $0.cgColor)) }
    }

    private static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        default: .denied
        }
    }

    // MARK: Looking again

    /// The app came forward, or something changed: look again a moment later.
    func refreshSoon(after delay: TimeInterval = 0.3) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    private func watchStore() {
        withObservationTracking {
            _ = store.tasks
            _ = store.filed
            _ = store.trashed
            _ = store.today
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.refreshSoon(after: Self.settle)
                self?.watchStore()
            }
        }
    }

    /// Brings Today in step with Reminders. `pruning` also takes away tasks from lists that are
    /// no longer picked: only when the user unpicks one here, as another device may show that list.
    func refresh(pruning: Bool = false) async {
        guard isOn else { return }
        guard !running else { rerun = true; return }
        running = true
        defer {
            running = false
            if rerun { rerun = false; refreshSoon() }
        }

        let shown = shownListIDs
        let selected = eventStore.calendars(for: .reminder).filter { shown.contains($0.calendarIdentifier) }
        let open = selected.isEmpty ? [] : await fetch(
            eventStore.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: selected))
        guard isOn else { return }
        let today = Self.dayString(store.today)
        let now = store.now()

        var wanted: [String: ReminderFacts] = [:]
        for r in open where r.dueDay.map({ $0 <= today }) ?? true { wanted[r.link.storedValue] = r }

        var dismissed = Set(UserDefaults.standard.stringArray(forKey: Self.dismissedKey) ?? [])
        dismissed.formUnion(store.trashed.compactMap { $0.reminder?.storedValue })
        // Today's and those planned for later: a reminder moved to a day to come waits on Later.
        let openTasks = (store.tasks + store.later).filter { $0.reminder != nil }
        for task in openTasks { dismissed.remove(task.reminder!.storedValue) }
        saveDismissed(dismissed)

        var changes = FinitoStore.ReminderChanges()
        var openKeys = Set<String>()
        // The same reminder twice: a reminder made from a task typed on another device can get
        // here before that task does. The typed one stays; the one brought in from Reminders goes.
        var byKey: [String: [TaskItem]] = [:]
        for task in openTasks { byKey[task.reminder!.storedValue, default: []].append(task) }
        var doubled = Set<UUID>()
        for (_, same) in byKey where same.count > 1 {
            let keep = same.first { $0.id != $0.reminder!.taskID } ?? same[0]
            for task in same where task.id != keep.id { doubled.insert(task.id); changes.remove.append(task.id) }
        }
        for task in openTasks where !doubled.contains(task.id) {
            guard let link = task.reminder else { continue }
            openKeys.insert(link.storedValue)
            if let r = wanted[link.storedValue] {
                if !r.title.isEmpty, r.title != task.title { changes.retitle.append((task.id, r.title)) }
                continue
            }
            let found = items(for: link.externalID)
            guard !found.isEmpty else {
                // Gone from Reminders, or not here yet: give a reminder from another device time to arrive.
                if now.timeIntervalSince(task.createdAt) > 3600 { changes.remove.append(task.id) }
                continue
            }
            let planned = task.plan != nil
            if let done = found.first(where: { $0.isCompleted && $0.dueDay == link.dueDay })
                ?? (found.allSatisfy(\.isCompleted) ? found.first : nil) {
                changes.file.append((task.id, done.completionDate ?? now))
            } else if let r = found.first(where: { !$0.isCompleted }) {
                if r.repeats, !planned, (r.dueDay ?? "") > (link.dueDay ?? "") {
                    // A repeating reminder completed in Reminders moves on to its next date.
                    changes.file.append((task.id, now))
                } else if !shown.contains(r.listID) {
                    if pruning { changes.remove.append(task.id) }
                } else if r.dueDay == link.dueDay {
                    // Planned for later here and still due then: it waits on Later.
                    disagreeing[task.id] = nil
                } else if planned, now.timeIntervalSince(disagreeing[task.id] ?? now) < Self.catchUp {
                    if disagreeing[task.id] == nil { disagreeing[task.id] = now }
                } else if let day = r.dueDay, day > today {
                    // Moved to a day to come: it waits on Later for that day.
                    changes.relink.append((task.id, r.link, TaskPlan(storedValue: day)))
                } else {
                    // Moved to today, an earlier day or no day: it's on Today, as that.
                    changes.relink.append((task.id, r.link, nil))
                    openKeys.insert(r.link.storedValue)
                }
            }
        }

        let recentlyFiled = Dictionary(
            store.filed.filter { $0.reminder != nil && now.timeIntervalSince($0.filedAt) < 2 * 86_400 }
                .map { ($0.reminder!.storedValue, $0) },
            uniquingKeysWith: { a, _ in a })
        var waiting = false
        for (key, r) in wanted where !openKeys.contains(key) && !dismissed.contains(key) {
            if let filed = recentlyFiled[key] {
                // Ticked off in Finito (here, in the widget or on another device): Reminders hears it.
                if now.timeIntervalSince(filed.filedAt) >= Self.settle - 0.5 { complete(r.link) } else { waiting = true }
                continue
            }
            guard !r.title.isEmpty else { continue }
            changes.add.append(TaskItem(id: r.link.taskID, title: r.title, createdAt: now, reminder: r.link))
        }
        // Reminders comes in the order Reminders keeps; give new arrivals a steady order.
        changes.add.sort { ($0.reminder?.dueDay ?? "~", $0.title) < ($1.reminder?.dueDay ?? "~", $1.title) }
        disagreeing = disagreeing.filter { id, _ in openTasks.contains { $0.id == id } }
        store.applyReminderChanges(changes)
        if sendOutbox() { waiting = true }
        if waiting { refreshSoon(after: Self.settle) }
    }

    // MARK: Sending new tasks

    private var outbox: [String] {
        get { UserDefaults.standard.stringArray(forKey: Self.outboxKey) ?? [] }
        set { UserDefaults.standard.set(Array(newValue.suffix(500)), forKey: Self.outboxKey) }
    }

    /// Makes reminders of the tasks typed here since the last look, in the list Settings
    /// names, once Undo has passed. A task planned for a day goes with that day; one on
    /// Someday, repeating or on the shared list stays Finito's own. Returns whether some
    /// are still waiting for Undo.
    private func sendOutbox() -> Bool {
        let waiting = outbox
        guard !waiting.isEmpty else { return false }
        guard let listID = saveListID,
              let list = eventStore.calendars(for: .reminder).first(where: { $0.calendarIdentifier == listID }),
              list.allowsContentModifications else {
            outbox = []
            return false
        }
        let now = store.now()
        var keep: [String] = []
        for key in waiting {
            guard let id = UUID(uuidString: key),
                  let task = store.task(id) ?? store.laterTask(id),
                  task.reminder == nil, task.recurrenceID == nil, task.list == nil, task.plan != .someday else { continue }
            guard now.timeIntervalSince(task.createdAt) >= Self.settle - 0.5 else { keep.append(key); continue }
            let r = EKReminder(eventStore: eventStore)
            r.title = task.title
            r.calendar = list
            if let day = task.plan?.date(calendar: store.calendar) {
                r.dueDateComponents = store.calendar.dateComponents([.year, .month, .day], from: day)
            }
            do {
                try eventStore.save(r, commit: true)
            } catch {
                continue
            }
            let facts = ReminderFacts(r)
            store.linkReminder(id, to: facts.link)
        }
        outbox = keep
        return !keep.isEmpty
    }

    private func saveDismissed(_ keys: Set<String>) {
        UserDefaults.standard.set(Array(keys.sorted().suffix(500)), forKey: Self.dismissedKey)
    }

    private func fetch(_ predicate: NSPredicate) async -> [ReminderFacts] {
        await withCheckedContinuation { (cont: CheckedContinuation<[ReminderFacts], Never>) in
            eventStore.fetchReminders(matching: predicate) { reminders in
                cont.resume(returning: (reminders ?? []).map(ReminderFacts.init))
            }
        }
    }

    private func reminders(for externalID: String) -> [EKReminder] {
        eventStore.calendarItems(withExternalIdentifier: externalID).compactMap { $0 as? EKReminder }
    }

    private func items(for externalID: String) -> [ReminderFacts] {
        reminders(for: externalID).map(ReminderFacts.init)
    }

    // MARK: Writing to Reminders

    private func complete(_ link: ReminderLink) {
        guard let r = reminders(for: link.externalID)
            .first(where: { !$0.isCompleted && ReminderFacts.day(of: $0) == link.dueDay }) else { return }
        r.isCompleted = true
        try? eventStore.save(r, commit: true)
    }

    private func reopen(_ link: ReminderLink) {
        guard isOn, let r = reminders(for: link.externalID)
            .first(where: { $0.isCompleted && ReminderFacts.day(of: $0) == link.dueDay }) else { return }
        r.isCompleted = false
        try? eventStore.save(r, commit: true)
    }

    /// Planned for another day here: the reminder's due date moves with it.
    private func move(_ old: ReminderLink, to new: ReminderLink) {
        guard isOn, let r = reminders(for: old.externalID).first(where: { !$0.isCompleted && ReminderFacts.day(of: $0) == old.dueDay })
            ?? reminders(for: old.externalID).first(where: { !$0.isCompleted }) else { return }
        guard let day = new.dueDay.flatMap({ TaskPlan(storedValue: $0)?.date(calendar: .current) }) else { return }
        var due = Calendar.current.dateComponents([.year, .month, .day], from: day)
        // A reminder with a time keeps its time on the new day.
        if let old = r.dueDateComponents, let hour = old.hour {
            due.hour = hour
            due.minute = old.minute
        }
        r.dueDateComponents = due
        try? eventStore.save(r, commit: true)
    }

    private func rename(_ link: ReminderLink, to title: String) {
        guard isOn, let r = reminders(for: link.externalID).first(where: { ReminderFacts.day(of: $0) == link.dueDay })
            ?? reminders(for: link.externalID).first, r.title != title else { return }
        r.title = title
        try? eventStore.save(r, commit: true)
    }

    // MARK: Days

    nonisolated static func dayString(year: Int, month: Int, day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    nonisolated static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return dayString(year: c.year ?? 0, month: c.month ?? 0, day: c.day ?? 0)
    }
}
