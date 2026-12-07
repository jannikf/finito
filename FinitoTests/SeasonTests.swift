import XCTest
@testable import Finito

final class SeasonTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    private func filed(_ title: String, _ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> FiledItem {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
        return FiledItem(id: UUID(), title: title, createdAt: date, filedAt: date)
    }

    func testASeasonsActs() {
        let items = [
            filed("Old", 2025, 12, 31),
            filed("First", 2026, 1, 2, hour: 9),
            filed("B", 2026, 3, 10), filed("C", 2026, 3, 10), filed("D", 2026, 3, 10),  // a Tuesday
            filed("E", 2026, 3, 11),
            filed("F", 2026, 7, 7),  // a Tuesday
        ]
        let cleared: Set<String> = ["2025-12-31", "2026-03-10", "2026-03-11", "2026-03-12", "2026-07-07"]
        let s = Season(year: 2026, filed: items, clearedDays: cleared, calendar: calendar)
        XCTAssertEqual(s.finished, 6)
        XCTAssertEqual(s.daysOnStage, 4)
        XCTAssertEqual(s.busiestDay?.count, 3)
        XCTAssertEqual(s.busiestDay?.day, calendar.date(from: DateComponents(year: 2026, month: 3, day: 10)))
        XCTAssertEqual(s.bestMonth?.month, 3)
        XCTAssertEqual(s.bestMonth?.count, 4)
        XCTAssertEqual(s.favouriteWeekday?.weekday, 3)
        XCTAssertEqual(s.favouriteWeekday?.count, 4)
        XCTAssertEqual(s.clearedDays, 4)
        XCTAssertEqual(s.longestEncore, 3)
        XCTAssertEqual(s.opening?.title, "First")
        XCTAssertEqual(Season.years(in: items, calendar: calendar), [2026, 2025])
    }

    func testAnEmptyYear() {
        let s = Season(year: 2030, filed: [], clearedDays: [], calendar: calendar)
        XCTAssertEqual(s.finished, 0)
        XCTAssertNil(s.busiestDay)
        XCTAssertNil(s.opening)
        XCTAssertEqual(s.longestEncore, 0)
    }
}
