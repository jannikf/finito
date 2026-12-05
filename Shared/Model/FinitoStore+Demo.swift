import Foundation

extension FinitoStore {
    /// Demo content for screenshots; never written to disk.
    static func demo() -> FinitoStore {
        let cal = Calendar.current
        let now = Date()
        // Launch arguments pick other states for screenshots: a crowded list, or a cleared one.
        var titles = ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday", "Return library books"]
        if Launch.has(.crowded) {
            titles += ["Answer emails", "Book dinner", "Plan next trip", "Buy stamps", "Fix the shelf", "Call the plumber"]
        }
        // Long enough that Up Next scrolls out of sight, for dragging a task all the way up.
        if Launch.has(.long) { titles += (1...14).map { "Errand \($0)" } }
        if Launch.has(.finale) { titles = ["Return library books"] }
        if Launch.has(.cleared) { titles = [] }
        let tasks = titles.enumerated().map { TaskItem(title: $1, createdAt: now, sortKey: Double($0)) }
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
        let filed = past.reversed().flatMap { daysAgo, titles in
            let day = cal.date(byAdding: .day, value: -daysAgo, to: now)!
            return titles.enumerated().map { i, title in
                let at = min(cal.date(bySettingHour: 9 + i * 2, minute: 15, second: 0, of: day)!, now)
                return FiledItem(id: UUID(), title: title, createdAt: at, filedAt: at)
            }
        }
        var trashed: [TrashedItem] = []
        if !Launch.has(.emptyTrash) {
            trashed = [("Buy a new kettle", 0.05), ("Cancel newspaper", 1.2)].map { title, daysAgo in
                let at = now.addingTimeInterval(-daysAgo * 86_400)
                return TrashedItem(id: UUID(), title: title, createdAt: at, trashedAt: at)
            }
        }
        return FinitoStore(persistence: nil, snapshot: FinitoSnapshot(tasks: tasks, filed: filed, trashed: trashed))
    }
}
