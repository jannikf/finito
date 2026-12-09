import Foundation

extension FinitoStore {
    /// Demo content for screenshots; never written to disk.
    static func demo() -> FinitoStore {
        let cal = Calendar.current
        let now = Date()
        // Launch arguments pick other states for screenshots: a crowded list, or a cleared one.
        var titles = [String(localized: "Call Mom"), String(localized: "Book a haircut"), String(localized: "Do laundry"), String(localized: "Reply to Anna about Saturday"), String(localized: "Return library books")]
        if Launch.has(.crowded) {
            titles += [String(localized: "Answer emails"), String(localized: "Book dinner"), String(localized: "Plan next trip"), String(localized: "Buy stamps"), String(localized: "Fix the shelf"), String(localized: "Call the plumber")]
        }
        // Long enough that Up Next scrolls out of sight, for dragging a task all the way up.
        if Launch.has(.long) { titles += (1...14).map { String(localized: "Errand \($0)") } }
        if Launch.has(.finale) { titles = [String(localized: "Return library books")] }
        if Launch.has(.cleared) { titles = [] }
        let tasks = titles.enumerated().map { TaskItem(title: $1, createdAt: now, sortKey: Double($0)) }
        var past: [(Int, [String])] = [
            (0, [String(localized: "Water the plants"), String(localized: "Pay electricity bill"), String(localized: "Pick up dry cleaning")]),
            (1, [String(localized: "Renew passport photo"), String(localized: "Email landlord"), String(localized: "Buy birthday card"), String(localized: "Clean the fridge")]),
            (3, [String(localized: "Schedule dentist"), String(localized: "Back up phone")]),
            (6, [String(localized: "Fix the bike tyre"), String(localized: "Send invoice"), String(localized: "Order printer ink"), String(localized: "Call the bank"), String(localized: "Meal prep")]),
            (9, [String(localized: "Book train tickets"), String(localized: "Return parcel")]),
            (11, [String(localized: "Pay rent"), String(localized: "Call the vet"), String(localized: "Tidy the desk")]),
            (14, [String(localized: "Renew insurance")]),
            (18, [String(localized: "Plan weekend"), String(localized: "Buy coffee beans"), String(localized: "Email Sam"), String(localized: "Wash the car")]),
            (23, [String(localized: "Sort photos"), String(localized: "Change bedsheets")]),
            (31, [String(localized: "Cancel gym trial"), String(localized: "Order glasses"), String(localized: "Write thank-you note")]),
            (38, [String(localized: "Defrost freezer"), String(localized: "Fix the shelf")]),
            (44, [String(localized: "File tax papers"), String(localized: "Book flu jab"), String(localized: "Clean the oven")]),
        ]
        if Launch.has(.nothingToday) { past.removeFirst() }
        let filed = past.reversed().flatMap { daysAgo, titles in
            let day = cal.date(byAdding: .day, value: -daysAgo, to: now)!
            return titles.enumerated().map { i, title in
                let at = min(cal.date(bySettingHour: 9 + i * 2, minute: 15, second: 0, of: day)!, now)
                return FiledItem(id: UUID(), title: title, createdAt: at, filedAt: at)
            }
        }
        var trashed: [TrashedItem] = []
        if !Launch.has(.emptyTrash) {
            trashed = [(String(localized: "Buy a new kettle"), 0.05), (String(localized: "Cancel newspaper"), 1.2)].map { title, daysAgo in
                let at = now.addingTimeInterval(-daysAgo * 86_400)
                return TrashedItem(id: UUID(), title: title, createdAt: at, trashedAt: at)
            }
        }
        return FinitoStore(persistence: nil, snapshot: FinitoSnapshot(tasks: tasks, filed: filed, trashed: trashed))
    }
}
