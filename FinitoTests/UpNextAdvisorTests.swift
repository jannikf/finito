import XCTest
@testable import Finito

final class UpNextAdvisorTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: hour, minute: minute))!
    }

    private func task(_ title: String, _ minutes: Int?) -> TaskItem {
        var t = TaskItem(title: title, createdAt: at(8), sortKey: 0)
        t.estimate = minutes
        return t
    }

    func testSuggestsTheBiggestTaskThatFitsBeforeTheNextEvent() {
        let report = task("Report", 120), mail = task("Mail", 15), call = task("Call", 30), x = task("X", nil)
        let s = UpNextAdvisor.suggest(tasks: [report, mail, call, x], now: at(13), nextEvent: at(13, 40), calendar: calendar)
        XCTAssertEqual(s, .init(taskID: call.id, reason: .fitsBefore(at(13, 40))))
    }

    func testNoSuggestionWhenUpNextFitsOrNothingElseDoes() {
        let call = task("Call", 30), report = task("Report", 120)
        XCTAssertNil(UpNextAdvisor.suggest(tasks: [call, report], now: at(13), nextEvent: at(14), calendar: calendar))
        XCTAssertNil(UpNextAdvisor.suggest(tasks: [report, task("Big", 90)], now: at(13), nextEvent: at(14), calendar: calendar))
        // Up Next without an estimate: nothing to go on.
        XCTAssertNil(UpNextAdvisor.suggest(tasks: [task("A", nil), call], now: at(13), nextEvent: at(13, 20), calendar: calendar))
        // One task: nothing to suggest instead.
        XCTAssertNil(UpNextAdvisor.suggest(tasks: [report], now: at(13), nextEvent: at(13, 20), calendar: calendar))
    }

    func testFarOffEventsLeaveItToTheTimeOfDay() {
        let report = task("Report", 120), mail = task("Mail", 10)
        XCTAssertNil(UpNextAdvisor.suggest(tasks: [report, mail], now: at(13), nextEvent: at(18), calendar: calendar))
        XCTAssertEqual(UpNextAdvisor.suggest(tasks: [report, mail], now: at(20), nextEvent: nil, calendar: calendar),
                       .init(taskID: mail.id, reason: .quickOne))
    }

    func testABigOneFirstInTheMorning() {
        let mail = task("Mail", 10), report = task("Report", 120), deck = task("Deck", 60)
        XCTAssertEqual(UpNextAdvisor.suggest(tasks: [mail, deck, report], now: at(9), nextEvent: nil, calendar: calendar),
                       .init(taskID: report.id, reason: .bigOne))
        XCTAssertNil(UpNextAdvisor.suggest(tasks: [mail, deck, report], now: at(15), nextEvent: nil, calendar: calendar))
    }
}
