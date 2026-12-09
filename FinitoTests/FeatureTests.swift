import XCTest
@testable import Finito

/// Settings → Advanced: a feature turned off is off where tasks are typed, too.
@MainActor
final class FeatureTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return c
    }()
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))! }

    override func tearDown() {
        for feature in Feature.allCases { UserDefaults.standard.removeObject(forKey: feature.key) }
        super.tearDown()
    }

    private func turnOff(_ features: Feature...) {
        for feature in features { UserDefaults.standard.set(false, forKey: feature.key) }
    }

    func testExtrasStartOff() {
        XCTAssertEqual(Set(Feature.allCases.filter { !$0.startsOn }), [.laterDays, .someday, .focusTimer])
        XCTAssertEqual(Set(Feature.allCases.map(\.key)).count, Feature.allCases.count)
    }

    func testTypedWordsStillComeOffWhenTheirFeatureIsOff() {
        turnOff(.laterDays, .someday, .estimates)
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        let report = s.addTyped("Write report tomorrow 2h")!
        XCTAssertEqual(s.task(report.task.id)?.title, "Write report")
        XCTAssertNil(s.task(report.task.id)?.plan, "Stays on Today")
        XCTAssertNil(s.task(report.task.id)?.estimate)
        let learn = s.addTyped("Learn Italian someday")!
        XCTAssertNotNil(s.task(learn.task.id), "Stays on Today")
        XCTAssertTrue(s.later.isEmpty)
    }

    func testTypedWordsApplyWhileOn() {
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        let report = s.addTyped("Write report tomorrow 2h")!
        XCTAssertEqual(s.laterTask(report.task.id)?.estimate, 120)
        XCTAssertNotNil(s.laterTask(report.task.id)?.plan)
    }

    /// A repeat isn't a later-days feature: one not due today still waits for its first day.
    func testARepeatStillWaitsForItsDay() {
        turnOff(.laterDays)
        let s = FinitoStore(persistence: nil, now: { self.today }, calendar: calendar)
        let rent = s.addTyped("Pay rent every 1st")!
        XCTAssertNotNil(s.laterTask(rent.task.id))
    }
}
