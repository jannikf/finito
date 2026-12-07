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
/// and completing one in Reminders files it here. Deleting one here leaves the reminder alone and
/// keeps it out of Finito. Tasks typed into Finito stay Finito's own.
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

    private static let onKey = "remindersOn"
    private static let listsKey = "remindersLists"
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
        focus = UserDefaults.standard.data(forKey: Self.focusKey).flatMap { try? JSONDecoder().decode(FocusLimit.self, from: $0) }
        store.onReminderEdit = { [weak self] edit in
            switch edit {
            case .renamed(let link, let title): self?.rename(link, to: title)
            case .reopened(let link): self?.reopen(link)
            }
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
        Task { await refresh(pruning: true) }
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
        let openTasks = store.tasks.filter { $0.reminder != nil }
        for task in openTasks { dismissed.remove(task.reminder!.storedValue) }
        saveDismissed(dismissed)

        var changes = FinitoStore.ReminderChanges()
        var openKeys = Set<String>()
        for task in openTasks {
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
            if let done = found.first(where: { $0.isCompleted && $0.dueDay == link.dueDay })
                ?? (found.allSatisfy(\.isCompleted) ? found.first : nil) {
                changes.file.append((task.id, done.completionDate ?? now))
            } else if let r = found.first(where: { !$0.isCompleted }) {
                if r.repeats, (r.dueDay ?? "") > (link.dueDay ?? "") {
                    // A repeating reminder completed in Reminders moves on to its next date.
                    changes.file.append((task.id, now))
                } else if !shown.contains(r.listID) {
                    if pruning { changes.remove.append(task.id) }
                } else {
                    // Moved to another day: this day's task goes; the new day brings its own.
                    changes.remove.append(task.id)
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
        store.applyReminderChanges(changes)
        if waiting { refreshSoon(after: Self.settle) }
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
