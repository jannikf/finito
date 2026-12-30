import Foundation

/// When a planned task is for, as Later groups them under "Coming up": tomorrow, the rest of
/// this week, next week (Monday to Sunday), and further on.
enum LaterGroup: CaseIterable, Hashable, Sendable {
    case tomorrow, thisWeek, nextWeek, later

    var title: String {
        switch self {
        case .tomorrow: String(localized: "Tomorrow")
        case .thisWeek: String(localized: "This Week")
        case .nextWeek: String(localized: "Next Week")
        case .later: String(localized: "Later On")
        }
    }

    static func of(_ day: Date, calendar: Calendar, today: Date) -> LaterGroup {
        let start = calendar.startOfDay(for: today)
        let day = calendar.startOfDay(for: day)
        let nextMonday = TaskPlan.nextWeek(calendar: calendar, today: today).date(calendar: calendar) ?? .distantFuture
        let weekAfter = calendar.date(byAdding: .day, value: 7, to: nextMonday) ?? .distantFuture
        if day <= (calendar.date(byAdding: .day, value: 1, to: start) ?? start) { return .tomorrow }
        if day < nextMonday { return .thisWeek }
        if day < weekAfter { return .nextWeek }
        return .later
    }

    /// The planned tasks (soonest first) in their groups, leaving out the empty ones.
    static func grouped(_ scheduled: [TaskItem], calendar: Calendar, today: Date) -> [(group: LaterGroup, tasks: [TaskItem])] {
        var groups: [LaterGroup: [TaskItem]] = [:]
        for task in scheduled {
            guard let day = task.plan?.date(calendar: calendar) else { continue }
            groups[of(day, calendar: calendar, today: today), default: []].append(task)
        }
        return allCases.compactMap { group in groups[group].map { (group, $0) } }
    }
}
