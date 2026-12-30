import CloudKit
import XCTest
@testable import Finito

@MainActor
final class LaterTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    /// Noon on a day in December 2026; the 7th is a Monday.
    private func day(_ d: Int, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: d, hour: 12))!
    }

    func testPlansRoundTripAsStrings() {
        let plan = TaskPlan.on(day(9), calendar: calendar)
        XCTAssertEqual(plan, .day("2026-12-09"))
        XCTAssertEqual(TaskPlan(storedValue: plan.storedValue), plan)
        XCTAssertEqual(TaskPlan(storedValue: "someday"), .someday)
        XCTAssertNil(TaskPlan(storedValue: "2026-13-01"))
        XCTAssertNil(TaskPlan(storedValue: "tomorrow"))
        XCTAssertEqual(plan.date(calendar: calendar), calendar.startOfDay(for: day(9)))
    }

    func testLabels() {
        let today = day(7)
        XCTAssertEqual(TaskPlan.on(day(8), calendar: calendar).label(calendar: calendar, today: today), "Tomorrow")
        XCTAssertEqual(TaskPlan.someday.label(calendar: calendar, today: today), "Someday")
        XCTAssertEqual(TaskPlan.nextWeek(calendar: calendar, today: today).date(calendar: calendar)
                           .map { calendar.component(.weekday, from: $0) }, 2, "Monday")
    }

    /// "Coming up" by when (#71). The 7th is a Monday, the 9th a Wednesday.
    func testGroupsByWhen() {
        let today = day(9)
        func group(_ d: Int, month: Int = 12) -> LaterGroup { LaterGroup.of(day(d, month: month), calendar: calendar, today: today) }
        XCTAssertEqual(group(10), .tomorrow)
        XCTAssertEqual(group(11), .thisWeek)
        XCTAssertEqual(group(13), .thisWeek, "Sunday is still this week")
        XCTAssertEqual(group(14), .nextWeek, "Monday starts next week")
        XCTAssertEqual(group(20), .nextWeek)
        XCTAssertEqual(group(21), .later)
        // From a Sunday, tomorrow is next week's Monday: it's tomorrow.
        XCTAssertEqual(LaterGroup.of(day(14), calendar: calendar, today: day(13)), .tomorrow)
        XCTAssertEqual(LaterGroup.of(day(15), calendar: calendar, today: day(13)), .nextWeek)

        // With weeks starting on Sunday, next week is still Monday to Sunday.
        var us = calendar
        us.firstWeekday = 1
        XCTAssertEqual(LaterGroup.of(day(13), calendar: us, today: today), .thisWeek)
        XCTAssertEqual(LaterGroup.of(day(14), calendar: us, today: today), .nextWeek)

        let s = FinitoStore(persistence: nil, now: { today }, calendar: calendar)
        for (title, d) in [("Far", 30), ("Mon", 14), ("Thu", 10), ("Fri", 11)] {
            let task = s.add(title)!
            s.setPlan(task.id, to: .on(day(d), calendar: calendar))
        }
        let grouped = LaterGroup.grouped(s.scheduled, calendar: calendar, today: today)
        XCTAssertEqual(grouped.map(\.group), [.tomorrow, .thisWeek, .nextWeek, .later])
        XCTAssertEqual(grouped.map { $0.tasks.map(\.title) }, [["Thu"], ["Fri"], ["Mon"], ["Far"]])
    }

    func testPlanningTakesATaskOffTodayUntilItsDay() {
        var time = day(7)
        let s = FinitoStore(persistence: nil, now: { time }, calendar: calendar)
        let a = s.add("A")!
        let b = s.add("B")!
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        s.setPlan(a.id, to: .on(day(9), calendar: calendar))
        XCTAssertEqual(s.tasks.map(\.title), ["B"])
        XCTAssertEqual(s.scheduled.map(\.title), ["A"])
        XCTAssertEqual(log, [.save(a.id)])

        time = day(8)
        s.refreshDay()
        XCTAssertEqual(s.tasks.map(\.title), ["B"])

        time = day(9)
        s.refreshDay()
        XCTAssertEqual(s.tasks.map(\.title), ["B", "A"])
        XCTAssertNil(s.task(a.id)?.plan)
        XCTAssertTrue(s.later.isEmpty)
        XCTAssertGreaterThan(s.tasks[1].sortKey, s.task(b.id)!.sortKey)
    }

    func testSomedayWaitsUntilBroughtBack() {
        var time = day(7)
        let s = FinitoStore(persistence: nil, now: { time }, calendar: calendar)
        let a = s.add("A")!
        s.add("B")
        s.setPlan(a.id, to: .someday)
        time = day(20)
        s.refreshDay()
        XCTAssertEqual(s.someday.map(\.title), ["A"])
        s.setPlan(a.id, to: nil)
        XCTAssertEqual(s.tasks.map(\.title), ["B", "A"])
        XCTAssertTrue(s.later.isEmpty)
    }

    func testTodayOrAPastDayKeepsItOnTheList() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        let a = s.add("A")!
        s.setPlan(a.id, to: .on(day(7), calendar: calendar))
        s.setPlan(a.id, to: .on(day(3), calendar: calendar))
        XCTAssertEqual(s.tasks.map(\.id), [a.id])
        XCTAssertTrue(s.later.isEmpty)
    }

    func testRemindersDontGoOnSomeday() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        let link = ReminderLink(externalID: "x", dueDay: nil)
        s.applyReminderChanges(.init(add: [TaskItem(id: link.taskID, title: "R", createdAt: day(7), reminder: link)]))
        s.setPlan(link.taskID, to: .someday)
        XCTAssertEqual(s.tasks.count, 1)
        XCTAssertTrue(s.later.isEmpty)
    }

    /// Planned for a day here, the reminder's due date moves with it (#5).
    func testPlanningAReminderMovesItsDueDate() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        var edits: [ReminderEdit] = []
        s.onReminderEdit = { edits.append($0) }
        let link = ReminderLink(externalID: "x", dueDay: nil)
        s.applyReminderChanges(.init(add: [TaskItem(id: link.taskID, title: "R", createdAt: day(7), reminder: link)]))
        s.setPlan(link.taskID, to: .on(day(9), calendar: calendar))
        XCTAssertTrue(s.tasks.isEmpty)
        let moved = ReminderLink(externalID: "x", dueDay: "2026-12-09")
        XCTAssertEqual(s.laterTask(link.taskID)?.reminder, moved, "Same task, its link on the new day")
        guard case .planned(let old, let new)? = edits.last else { return XCTFail("Reminders not told") }
        XCTAssertEqual(old, link)
        XCTAssertEqual(new, moved)

        // Back to Today: due today.
        s.setPlan(link.taskID, to: nil)
        XCTAssertEqual(s.task(link.taskID)?.reminder?.dueDay, "2026-12-07")
        guard case .planned(_, let back)? = edits.last else { return XCTFail() }
        XCTAssertEqual(back.dueDay, "2026-12-07")
    }

    /// Moved in Reminders: the task follows to Later, and back, and is filed from there.
    func testReminderChangesReachLaterTasks() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        let link = ReminderLink(externalID: "x", dueDay: "2026-12-07")
        let id = link.taskID
        s.applyReminderChanges(.init(add: [TaskItem(id: id, title: "R", createdAt: day(7), reminder: link)]))
        s.add("Mine")
        let friday = ReminderLink(externalID: "x", dueDay: "2026-12-11")
        s.applyReminderChanges(.init(relink: [(id, friday, .day("2026-12-11"))]))
        XCTAssertEqual(s.laterTask(id)?.plan, .day("2026-12-11"))
        XCTAssertEqual(s.laterTask(id)?.reminder, friday)
        s.applyReminderChanges(.init(retitle: [(id, "R2")]))
        XCTAssertEqual(s.laterTask(id)?.title, "R2")
        let undated = ReminderLink(externalID: "x", dueDay: nil)
        s.applyReminderChanges(.init(relink: [(id, undated, nil)]))
        XCTAssertEqual(s.tasks.map(\.title), ["Mine", "R2"], "Back at the end of Today")
        s.applyReminderChanges(.init(relink: [(id, friday, .day("2026-12-11"))]))
        s.applyReminderChanges(.init(file: [(id, day(7))]))
        XCTAssertTrue(s.later.isEmpty)
        XCTAssertEqual(s.filed.last?.title, "R2")
    }

    /// Typed or imported here, a task can go to Reminders; one from iCloud or Reminders can't.
    func testOnlyTasksAddedHereAreOffered() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        var added: [UUID] = []
        s.onTaskAdded = { added.append($0) }
        let a = s.add("A")!
        let b = s.add("B", after: a.id)!
        let link = ReminderLink(externalID: "x", dueDay: nil)
        s.applyReminderChanges(.init(add: [TaskItem(id: link.taskID, title: "R", createdAt: day(7), reminder: link)]))
        XCTAssertEqual(added, [a.id, b.id])
        s.linkReminder(a.id, to: ReminderLink(externalID: "a", dueDay: nil))
        XCTAssertEqual(s.task(a.id)?.reminder?.externalID, "a", "Linked in place: same task")
    }

    func testLaterTasksCanBeRenamedAndDeleted() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        let a = s.add("A")!
        s.setPlan(a.id, to: .someday)
        s.rename(a.id, to: "A2")
        XCTAssertEqual(s.laterTask(a.id)?.title, "A2")
        XCTAssertNotNil(s.delete(a.id))
        XCTAssertTrue(s.later.isEmpty)
        XCTAssertEqual(s.trashed.map(\.title), ["A2"])
    }

    func testRemoteChangesMoveTasksBetweenLists() {
        let s = FinitoStore(persistence: nil, now: { self.day(7) }, calendar: calendar)
        let a = s.add("A")!
        var planned = a
        planned.plan = .someday
        s.applyRemote(saved: [.task(planned)], deleted: [])
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(s.someday.map(\.id), [a.id])
        s.applyRemote(saved: [.task(a)], deleted: [])
        XCTAssertEqual(s.tasks.map(\.id), [a.id])
        XCTAssertTrue(s.later.isEmpty)
        XCTAssertNotNil(s.syncedItem(a.id))
    }

    func testPlanSurvivesDiskAndICloud() throws {
        let task = TaskItem(title: "A", createdAt: day(7), sortKey: 3, plan: .day("2026-12-24"))
        let data = try JSONEncoder().encode(FinitoSnapshot(tasks: [], filed: [], later: [task]))
        let back = try JSONDecoder().decode(FinitoSnapshot.self, from: data)
        XCTAssertEqual(back.later, [task])

        let record = CKRecord(recordType: RecordMapper.taskType, recordID: RecordMapper.recordID(task.id))
        RecordMapper.fill(record, with: task)
        XCTAssertEqual(TaskItem(record: record, id: task.id)?.plan, .day("2026-12-24"))
    }
}

@MainActor
final class EstimateTests: XCTestCase {
    func testEstimatesAddUpForTodayOnly() {
        let s = FinitoStore(persistence: nil)
        let a = s.add("A")!
        let b = s.add("B")!
        let c = s.add("C")!
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        s.setEstimate(a.id, minutes: 30)
        s.setEstimate(b.id, minutes: 90)
        s.setEstimate(c.id, minutes: 60)
        s.setPlan(c.id, to: .someday)
        XCTAssertEqual(s.estimatedMinutes, 120)
        XCTAssertEqual(s.laterTask(c.id)?.estimate, 60)
        s.setEstimate(a.id, minutes: nil)
        s.setEstimate(a.id, minutes: 0)
        XCTAssertEqual(s.estimatedMinutes, 90)
        XCTAssertEqual(log, [.save(a.id), .save(b.id), .save(c.id), .save(c.id), .save(a.id)])
    }

    func testEstimateSurvivesICloud() {
        let task = TaskItem(title: "A", createdAt: Date(), estimate: 45)
        let record = CKRecord(recordType: RecordMapper.taskType, recordID: RecordMapper.recordID(task.id))
        RecordMapper.fill(record, with: task)
        XCTAssertEqual(TaskItem(record: record, id: task.id)?.estimate, 45)
    }

    func testShortLabels() {
        XCTAssertEqual(Estimate.short(15), "15m")
        XCTAssertEqual(Estimate.short(60), "1h")
        XCTAssertEqual(Estimate.short(90), "1h 30m")
        XCTAssertTrue(DayLoadNote(minutes: 7 * 60, dayHours: 6).isOver)
        XCTAssertFalse(DayLoadNote(minutes: 6 * 60, dayHours: 6).isOver)
    }
}
