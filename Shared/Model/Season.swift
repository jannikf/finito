import Foundation

/// La Stagione: a year of finished tasks, looked back on as an opera season.
struct Season: Equatable, Sendable {
    struct DayCount: Equatable, Sendable {
        let day: Date
        let count: Int
    }

    let year: Int
    /// Tasks finished in the year.
    let finished: Int
    /// Days with at least one task finished.
    let daysOnStage: Int
    let busiestDay: DayCount?
    /// The month with most finished, 1 to 12, and how many.
    let bestMonth: (month: Int, count: Int)?
    /// The weekday with most finished, 1 (Sunday) to 7, and how many.
    let favouriteWeekday: (weekday: Int, count: Int)?
    /// Days the list was cleared, and the longest run of them.
    let clearedDays: Int
    let longestEncore: Int
    /// The year's first finished task.
    let opening: FiledItem?

    static func == (a: Season, b: Season) -> Bool {
        a.year == b.year && a.finished == b.finished && a.daysOnStage == b.daysOnStage && a.busiestDay == b.busiestDay
            && a.bestMonth?.month == b.bestMonth?.month && a.bestMonth?.count == b.bestMonth?.count
            && a.favouriteWeekday?.weekday == b.favouriteWeekday?.weekday
            && a.favouriteWeekday?.count == b.favouriteWeekday?.count
            && a.clearedDays == b.clearedDays && a.longestEncore == b.longestEncore && a.opening == b.opening
    }

    /// The years with something finished, newest first.
    static func years(in filed: [FiledItem], calendar: Calendar) -> [Int] {
        Set(filed.map { calendar.component(.year, from: $0.filedAt) }).sorted(by: >)
    }

    init(year: Int, filed: [FiledItem], clearedDays: Set<String>, calendar: Calendar) {
        self.year = year
        let items = filed.filter { calendar.component(.year, from: $0.filedAt) == year }
            .sorted { $0.filedAt < $1.filedAt }
        finished = items.count
        opening = items.first

        let byDay = Dictionary(grouping: items) { calendar.startOfDay(for: $0.filedAt) }
        daysOnStage = byDay.count
        // Ties go to the earlier day, month or weekday, so the answer doesn't wander.
        busiestDay = byDay.map { DayCount(day: $0.key, count: $0.value.count) }
            .max { $0.count != $1.count ? $0.count < $1.count : $0.day > $1.day }

        let byMonth = Dictionary(grouping: items) { calendar.component(.month, from: $0.filedAt) }
        bestMonth = byMonth.map { (month: $0.key, count: $0.value.count) }
            .max { $0.count != $1.count ? $0.count < $1.count : $0.month > $1.month }

        let byWeekday = Dictionary(grouping: items) { calendar.component(.weekday, from: $0.filedAt) }
        favouriteWeekday = byWeekday.map { (weekday: $0.key, count: $0.value.count) }
            .max { $0.count != $1.count ? $0.count < $1.count : $0.weekday > $1.weekday }

        let cleared = clearedDays.filter { $0.hasPrefix("\(year)-") }
            .compactMap { TaskPlan(storedValue: $0)?.date(calendar: calendar) }.sorted()
        self.clearedDays = cleared.count
        var best = 0, run = 0
        var last: Date?
        for day in cleared {
            if let last, calendar.date(byAdding: .day, value: 1, to: last) == day { run += 1 } else { run = 1 }
            best = max(best, run)
            last = day
        }
        longestEncore = best
    }
}

extension FinitoStore {
    /// The years there's a season to look back on, newest first.
    var seasonYears: [Int] { Season.years(in: filed, calendar: calendar) }

    func season(_ year: Int) -> Season {
        Season(year: year, filed: filed, clearedDays: clearedDays, calendar: calendar)
    }
}
