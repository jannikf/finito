import XCTest
@testable import Finito

@MainActor
final class RepeatTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    /// Noon on a day in December 2026; the 7th is a Monday.
    private func day(_ d: Int, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: d, hour: 12))!
    }

    func testRules() {
        XCTAssertTrue(RepeatRule.daily.isDue(on: day(6), calendar: calendar))
        XCTAssertTrue(RepeatRule.weekdays.isDue(on: day(7), calendar: calendar))
        XCTAssertFalse(RepeatRule.weekdays.isDue(on: day(6), calendar: calendar))  // Sunday
        XCTAssertTrue(RepeatRule.weekly(weekday: 2).isDue(on: day(7), calendar: calendar))
        XCTAssertFalse(RepeatRule.weekly(weekday: 2).isDue(on: day(8), calendar: calendar))
        XCTAssertTrue(RepeatRule.monthly(day: 15).isDue(on: day(15), calendar: calendar))
        // The 31st in a 28-day month falls on its last day.
        XCTAssertTrue(RepeatRule.monthly(day: 31).isDue(on: day(28, month: 2), calendar: calendar))
    }

    func testStoredValuesRoundTrip() {
        for rule in [RepeatRule.daily, .weekdays, .weekly(weekday: 7), .monthly(day: 31)] {
            XCTAssertEqual(RepeatRule(storedValue: rule.storedValue), rule)
        }
        XCTAssertNil(RepeatRule(storedValue: "weekly:9"))
        XCTAssertNil(RepeatRule(storedValue: "hourly"))
    }

    func testCopyIDsAreTheSameOnEveryDeviceAndDifferEachDay() {
        let r = Recurrence(id: UUID(), title: "T", rule: .daily, createdAt: day(1), lastDay: day(1))
        XCTAssertEqual(r.copyID(for: day(5), calendar: calendar), r.copyID(for: day(5), calendar: calendar))
        XCTAssertNotEqual(r.copyID(for: day(5), calendar: calendar), r.copyID(for: day(6), calendar: calendar))
    }

    func testARepeatAddsACopyOnItsDayButNotWhileOneIsOpen() {
        var time = day(7)  // Monday
        let s = FinitoStore(persistence: nil, now: { time }, calendar: calendar)
        let task = s.add("Water the plants")!
        s.setRepeat(task.id, to: .daily)
        XCTAssertEqual(s.repeatRule(for: task.id), .daily)

        // Same day: the task is today's copy.
        s.refreshDay()
        XCTAssertEqual(s.tasks.count, 1)

        // Next day with today's still open: still one.
        time = day(8)
        s.refreshDay()
        XCTAssertEqual(s.tasks.count, 1)

        // Finished, then the next day: a fresh copy.
        _ = s.file(task.id)
        time = day(9)
        s.refreshDay()
        XCTAssertEqual(s.tasks.map(\.title), ["Water the plants"])
        XCTAssertEqual(s.tasks.first?.recurrenceID, s.recurrences.first?.id)
        XCTAssertNotEqual(s.tasks.first?.id, task.id)

        // Finished again the same day: nothing more until tomorrow.
        _ = s.file(s.tasks[0].id)
        s.refreshDay()
        XCTAssertTrue(s.tasks.isEmpty)
    }

    func testAMissedWeeklyDayStillBringsOneCopy() {
        var time = day(7)  // Monday
        let s = FinitoStore(persistence: nil, now: { time }, calendar: calendar)
        let task = s.add("Bins out")!
        s.setRepeat(task.id, to: .weekly(weekday: 2))
        _ = s.file(task.id)
        // Not opened next Monday; opened on Wednesday.
        time = day(16)
        s.refreshDay()
        XCTAssertEqual(s.tasks.map(\.title), ["Bins out"])
    }

    func testRenamingACopyRenamesTheOnesToCome() {
        let s = FinitoStore(persistence: nil, now: { Date(timeIntervalSince1970: 100_000) })
        let task = s.add("Old")!
        s.setRepeat(task.id, to: .daily)
        s.rename(task.id, to: "New")
        XCTAssertEqual(s.recurrences.first?.title, "New")
    }

    func testStoppingKeepsTheCopyAsAOneOffAndSyncsTheDelete() {
        let s = FinitoStore(persistence: nil, now: { Date(timeIntervalSince1970: 100_000) })
        var sent: [RecordChange] = []
        s.onLocalChange = { sent += $0 }
        let task = s.add("Gym")!
        s.setRepeat(task.id, to: .weekdays)
        let r = s.recurrences[0].id
        sent = []
        s.setRepeat(task.id, to: nil)
        XCTAssertTrue(s.recurrences.isEmpty)
        XCTAssertNil(s.tasks[0].recurrenceID)
        XCTAssertEqual(sent, [.delete(r), .save(task.id)])
    }

    func testRemoteRepeatsMerge() {
        let s = FinitoStore(persistence: nil)
        let r = Recurrence(id: UUID(), title: "From the Mac", rule: .daily, createdAt: .distantPast, lastDay: .distantPast)
        s.applyRemote(saved: [.recurrence(r)], deleted: [])
        XCTAssertEqual(s.recurrences, [r])
        s.applyRemote(saved: [], deleted: [r.id])
        XCTAssertTrue(s.recurrences.isEmpty)
    }
}
