import XCTest
@testable import Finito

@MainActor
final class EncoreTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    private func day(_ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hour))!
    }

    func testClearingTheListDayAfterDayCountsEncores() {
        var time = day(5)
        let s = FinitoStore(persistence: nil, now: { time }, calendar: calendar)
        for d in 5...7 {
            time = day(d)
            s.refreshDay()
            let t = s.add("Task \(d)")!
            XCTAssertNotNil(s.file(t.id))
        }
        XCTAssertEqual(s.encores, 3)
        XCTAssertEqual(s.longestEncores, 3)
        // The next morning the run stands until that day is cleared too.
        time = day(8, hour: 8)
        s.refreshDay()
        _ = s.add("Open")
        XCTAssertEqual(s.encores, 3)
        // A day missed: the run is over.
        time = day(10)
        s.refreshDay()
        XCTAssertEqual(s.encores, 0)
        XCTAssertEqual(s.longestEncores, 3)
    }

    func testOnlyAnEmptyListCountsAndUndoTakesItBack() {
        let time = day(7)
        let s = FinitoStore(persistence: nil, now: { time }, calendar: calendar)
        let a = s.add("A")!, b = s.add("B")!
        _ = s.file(a.id)
        XCTAssertEqual(s.encores, 0)
        let receipt = s.file(b.id)!
        XCTAssertEqual(s.encores, 1)
        s.undo(receipt)
        XCTAssertEqual(s.encores, 0)
    }

    func testClearedDaysAreSaved() throws {
        let snap = FinitoSnapshot(tasks: [], filed: [], clearedDays: ["2026-12-06", "2026-12-07"])
        let back = try JSONDecoder().decode(FinitoSnapshot.self, from: JSONEncoder().encode(snap))
        XCTAssertEqual(back.clearedDays, ["2026-12-06", "2026-12-07"])
        let s = FinitoStore(persistence: nil, snapshot: back, now: { self.day(7) }, calendar: calendar)
        XCTAssertEqual(s.encores, 2)
    }
}
