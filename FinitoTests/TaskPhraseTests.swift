import XCTest
@testable import Finito

@MainActor
final class TaskPhraseTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        c.firstWeekday = 2
        return c
    }()

    /// Monday 7 December 2026, noon.
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))! }

    private func parse(_ text: String) -> TaskPhrase { TaskPhrase.parse(text, today: today, calendar: calendar) }
    private func day(_ d: Int, month: Int = 12, year: Int = 2026) -> TaskPlan {
        .on(calendar.date(from: DateComponents(year: year, month: month, day: d))!, calendar: calendar)
    }

    func testDays() {
        XCTAssertEqual(parse("Call mum tomorrow"), TaskPhrase(title: "Call mum", plan: day(8)))
        XCTAssertEqual(parse("Tomorrow: call the bank"), TaskPhrase(title: "call the bank", plan: day(8)))
        XCTAssertEqual(parse("Buy milk today"), TaskPhrase(title: "Buy milk"))
        XCTAssertEqual(parse("Dentist on Friday"), TaskPhrase(title: "Dentist", plan: day(11)))
        XCTAssertEqual(parse("Dentist on fri"), TaskPhrase(title: "Dentist", plan: day(11)))
        // Today is Monday: "Monday" is next week's.
        XCTAssertEqual(parse("Team lunch monday"), TaskPhrase(title: "Team lunch", plan: day(14)))
        XCTAssertEqual(parse("Tidy garage this weekend"), TaskPhrase(title: "Tidy garage", plan: day(12)))
        XCTAssertEqual(parse("Book flights next week"), TaskPhrase(title: "Book flights", plan: day(14)))
        XCTAssertEqual(parse("Learn Italian someday"), TaskPhrase(title: "Learn Italian", plan: .someday))
        XCTAssertEqual(parse("Return parcel in 3 days"), TaskPhrase(title: "Return parcel", plan: day(10)))
        XCTAssertEqual(parse("Wrap presents by Dec 24"), TaskPhrase(title: "Wrap presents", plan: day(24)))
        XCTAssertEqual(parse("Renew passport on 3rd March"), TaskPhrase(title: "Renew passport", plan: day(3, month: 3, year: 2027)))
        XCTAssertEqual(parse("Pay rent on the 1st"), TaskPhrase(title: "Pay rent", plan: day(1, month: 1, year: 2027)))
    }

    func testRepeats() {
        XCTAssertEqual(parse("Pay rent every 1st"), TaskPhrase(title: "Pay rent", rule: .monthly(day: 1)))
        XCTAssertEqual(parse("Water plants every day"), TaskPhrase(title: "Water plants", rule: .daily))
        XCTAssertEqual(parse("Stand-up every weekday"), TaskPhrase(title: "Stand-up", rule: .weekdays))
        XCTAssertEqual(parse("Bins every Thursday"), TaskPhrase(title: "Bins", rule: .weekly(weekday: 5)))
        XCTAssertEqual(parse("Gym on Tuesdays"), TaskPhrase(title: "Gym", rule: .weekly(weekday: 3)))
        XCTAssertEqual(parse("Invoice every month"), TaskPhrase(title: "Invoice", rule: .monthly(day: 7)))
    }

    func testEstimates() {
        XCTAssertEqual(parse("Write report 2h"), TaskPhrase(title: "Write report", estimate: 120))
        XCTAssertEqual(parse("Write report for 45 minutes"), TaskPhrase(title: "Write report", estimate: 45))
        XCTAssertEqual(parse("Read half an hour"), TaskPhrase(title: "Read", estimate: 30))
        XCTAssertEqual(parse("Write report tomorrow 1.5h"), TaskPhrase(title: "Write report", plan: day(8), estimate: 90))
        XCTAssertEqual(parse("Run every day 30m"), TaskPhrase(title: "Run", rule: .daily, estimate: 30))
        XCTAssertEqual(parse("Prepare slides, takes about an hour"), TaskPhrase(title: "Prepare slides", estimate: 60))
        XCTAssertEqual(parse("Clean the oven at some point"), TaskPhrase(title: "Clean the oven", plan: .someday))
    }

    func testLeavesOrdinaryTitlesAlone() {
        for title in ["Read 1984", "Plan the weekend", "Where I sat", "Tomorrow", "Buy 2 hours of parking meter? no",
                      "Watch Monday Night Football", "Call Sam", "Write the daily standup notes"] {
            XCTAssertEqual(parse(title).title, title, title)
            XCTAssertFalse(parse(title).understoodSomething, title)
        }
    }

    func testAddingPlansARepeatForItsFirstDay() {
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        let added = s.addTyped("Pay rent every 1st")!
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(s.laterTask(added.task.id)?.plan, day(1, month: 1, year: 2027))
        XCTAssertEqual(s.repeatRule(for: added.task.id), nil)  // repeat is read from today's list…
        XCTAssertEqual(s.recurrences.first?.rule, .monthly(day: 1))
        XCTAssertEqual(s.laterTask(added.task.id)?.recurrenceID, s.recurrences.first?.id)

        let plain = s.addTyped("Pay rent every 1st", understands: false)!
        XCTAssertEqual(plain.task.title, "Pay rent every 1st")
        XCTAssertEqual(s.tasks.count, 1)
    }

    func testRepeatDueTodayStaysOnToday() {
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        let added = s.addTyped("Stretch every day 10m")!
        XCTAssertEqual(s.tasks.map(\.title), ["Stretch"])
        XCTAssertEqual(s.task(added.task.id)?.estimate, 10)
        XCTAssertEqual(s.repeatRule(for: added.task.id), .daily)
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@MainActor
final class ModelPhraseTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))! }
    private func day(_ d: Int, month: Int = 12, year: Int = 2026) -> TaskPlan {
        .on(calendar.date(from: DateComponents(year: year, month: month, day: d))!, calendar: calendar)
    }
    private func answer(_ title: String, inDays: Int = 0, weekday: String = "none", weekAfter: Bool = false,
                        dayOfMonth: Int = 0, month: Int = 0, repeats: String = "never", minutes: Int = 0) -> ModelPhrase {
        ModelPhrase(title: title, inDays: inDays, weekday: weekday, weekAfter: weekAfter, dayOfMonth: dayOfMonth,
                    month: month, repeats: repeats, minutes: minutes)
    }

    func testDatesAreWorkedOutHereAndCheckedAgainstTheWords() {
        // Answers the model actually gave, wrong arithmetic and all.
        XCTAssertEqual(answer("dentist", inDays: 4, weekday: "tuesday", weekAfter: true, dayOfMonth: 14, month: 12)
            .phrase(today: today, calendar: calendar, typed: "dentist the tuesday after next"),
                       TaskPhrase(title: "dentist", plan: day(15)))
        XCTAssertEqual(answer("call grandma on her birthday", dayOfMonth: 19, month: 12)
            .phrase(today: today, calendar: calendar, typed: "call grandma on her birthday the 19th"),
                       TaskPhrase(title: "call grandma on her birthday", plan: day(19)))
        XCTAssertEqual(answer("renew passport", dayOfMonth: 25, month: 12)
            .phrase(today: today, calendar: calendar, typed: "renew passport before christmas"),
                       TaskPhrase(title: "renew passport", plan: day(25)))
        // "Every other day" isn't in two days, nor every day.
        XCTAssertNil(answer("water the garden", inDays: 2, weekAfter: true, repeats: "daily")
            .phrase(today: today, calendar: calendar, typed: "water the garden every other day"))
        XCTAssertEqual(answer("prepare slides for the meeting", inDays: 3, weekday: "thursday", minutes: 60)
            .phrase(today: today, calendar: calendar, typed: "prepare slides for the meeting thursday week, takes about an hour"),
                       TaskPhrase(title: "prepare slides for the meeting", plan: day(10), estimate: 60))
    }

    func testMadeUpTitlesAreRefused() {
        XCTAssertNil(answer("Buy flowers", inDays: 1)
            .phrase(today: today, calendar: calendar, typed: "anniversary in a day"))
        XCTAssertNil(answer("1984").phrase(today: today, calendar: calendar, typed: "Read 1984"))
    }
}
#endif
