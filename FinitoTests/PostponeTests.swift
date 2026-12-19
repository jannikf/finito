import XCTest
@testable import Finito

/// Postponing a task from its menu: tomorrow, or Monday next week (#66).
@MainActor
final class PostponeTests: XCTestCase {
    private func calendar(_ zone: String = "Europe/Copenhagen", firstWeekday: Int = 2) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        c.firstWeekday = firstWeekday
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12, in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private func plans(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12, in calendar: Calendar) -> (TaskPlan, TaskPlan) {
        let today = date(y, m, d, hour: hour, in: calendar)
        return (Postpone.tomorrow.plan(calendar: calendar, today: today),
                Postpone.nextWeek.plan(calendar: calendar, today: today))
    }

    func testTomorrowAndNextMonday() {
        let c = calendar()
        // 2026-12-09 is a Wednesday.
        XCTAssertEqual(plans(2026, 12, 9, in: c).0, .day("2026-12-10"))
        XCTAssertEqual(plans(2026, 12, 9, in: c).1, .day("2026-12-14"))
        // From a Monday, a week on; from a Sunday, the next day.
        XCTAssertEqual(plans(2026, 12, 7, in: c).1, .day("2026-12-14"))
        XCTAssertEqual(plans(2026, 12, 13, in: c).1, .day("2026-12-14"))
        XCTAssertEqual(plans(2026, 12, 13, in: c).0, .day("2026-12-14"))
        // Just before midnight and just after it.
        XCTAssertEqual(plans(2026, 12, 9, hour: 23, in: c).0, .day("2026-12-10"))
        XCTAssertEqual(plans(2026, 12, 10, hour: 0, in: c).0, .day("2026-12-11"))
    }

    func testAcrossMonthAndYearEnds() {
        let c = calendar()
        XCTAssertEqual(plans(2026, 11, 30, in: c).0, .day("2026-12-01"))
        XCTAssertEqual(plans(2026, 12, 31, in: c).0, .day("2027-01-01"))
        // Thursday 31 Dec 2026: Monday is 4 Jan 2027.
        XCTAssertEqual(plans(2026, 12, 31, in: c).1, .day("2027-01-04"))
        XCTAssertEqual(plans(2028, 2, 28, in: c).0, .day("2028-02-29"))
    }

    func testAcrossDaylightSaving() {
        let c = calendar()
        // Summer time starts on Sunday 29 March 2026 and ends on Sunday 25 October.
        XCTAssertEqual(plans(2026, 3, 28, hour: 23, in: c).0, .day("2026-03-29"))
        XCTAssertEqual(plans(2026, 3, 29, hour: 0, in: c).0, .day("2026-03-30"))
        XCTAssertEqual(plans(2026, 3, 29, in: c).1, .day("2026-03-30"))
        XCTAssertEqual(plans(2026, 10, 24, hour: 23, in: c).0, .day("2026-10-25"))
        XCTAssertEqual(plans(2026, 10, 25, hour: 0, in: c).0, .day("2026-10-26"))
        // A zone whose clocks change at midnight.
        let santiago = calendar("America/Santiago")
        XCTAssertEqual(plans(2026, 9, 5, hour: 22, in: santiago).0, .day("2026-09-06"))
    }

    func testMondayWhateverDayTheWeekStartsOn() {
        let c = calendar(firstWeekday: 1)
        XCTAssertEqual(plans(2026, 12, 9, in: c).1, .day("2026-12-14"))
        XCTAssertEqual(plans(2026, 12, 13, in: c).1, .day("2026-12-14"))
    }

    func testPostponedTaskComesBackOnItsDay() {
        let c = calendar()
        var time = date(2026, 12, 9, in: c)
        let s = FinitoStore(persistence: nil, now: { time }, calendar: c)
        let a = s.add("A")!
        s.add("B")
        s.setPlan(a.id, to: Postpone.tomorrow.plan(calendar: c, today: s.today))
        XCTAssertEqual(s.tasks.map(\.title), ["B"])
        time = date(2026, 12, 10, in: c)
        s.refreshDay()
        XCTAssertEqual(s.tasks.map(\.title), ["B", "A"])
    }

    /// Undo puts the task back in its place on Today, not at the end.
    func testUnplanPutsItBackWhereItWas() {
        let c = calendar()
        let s = FinitoStore(persistence: nil, now: { self.date(2026, 12, 9, in: c) }, calendar: c)
        s.add("A")
        let b = s.add("B")!
        s.add("C")
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        let original = s.task(b.id)!
        s.setPlan(b.id, to: Postpone.nextWeek.plan(calendar: c, today: s.today))
        XCTAssertEqual(s.tasks.map(\.title), ["A", "C"])
        s.unplan(original)
        XCTAssertEqual(s.tasks.map(\.title), ["A", "B", "C"])
        XCTAssertNil(s.task(b.id)?.plan)
        XCTAssertTrue(s.later.isEmpty)
        XCTAssertEqual(log, [.save(b.id), .save(b.id)])
    }

    /// A reminder goes back to the due date it had, and Reminders hears it.
    func testUnplanGivesAReminderItsDueDateBack() {
        let c = calendar()
        let s = FinitoStore(persistence: nil, now: { self.date(2026, 12, 9, in: c) }, calendar: c)
        var edits: [ReminderEdit] = []
        s.onReminderEdit = { edits.append($0) }
        let link = ReminderLink(externalID: "x", dueDay: "2026-12-04")
        s.applyReminderChanges(.init(add: [TaskItem(id: link.taskID, title: "R", createdAt: date(2026, 12, 4, in: c), reminder: link)]))
        let original = s.task(link.taskID)!
        s.setPlan(link.taskID, to: Postpone.tomorrow.plan(calendar: c, today: s.today))
        XCTAssertEqual(s.laterTask(link.taskID)?.reminder?.dueDay, "2026-12-10")
        s.unplan(original)
        XCTAssertEqual(s.task(link.taskID)?.reminder, link)
        guard case .planned(let from, let to)? = edits.last else { return XCTFail("Reminders not told") }
        XCTAssertEqual(from.dueDay, "2026-12-10")
        XCTAssertEqual(to, link)
    }

    func testFinisherPostponesWithUndo() {
        let c = calendar()
        let s = FinitoStore(persistence: nil, now: { self.date(2026, 12, 9, in: c) }, calendar: c)
        let a = s.add("A")!
        s.add("B")
        let finisher = Finisher()
        finisher.removed = s.task(a.id)
        finisher.postpone(a, .nextWeek, in: s, animation: nil)
        XCTAssertNil(finisher.removed, "One slip at a time")
        XCTAssertEqual(finisher.postponed?.until, .nextWeek)
        XCTAssertEqual(s.laterTask(a.id)?.plan, .day("2026-12-14"))
        finisher.undoLatest(in: s)
        XCTAssertNil(finisher.postponed)
        XCTAssertEqual(s.tasks.map(\.title), ["A", "B"])
    }
}
