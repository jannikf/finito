import XCTest
@testable import Finito

@MainActor
final class FocusTimerTests: XCTestCase {
    private func timer() -> (FocusTimer, UserDefaults) {
        let defaults = UserDefaults(suiteName: "FocusTimerTests-\(UUID().uuidString)")!
        return (FocusTimer(defaults: defaults, notifies: false), defaults)
    }

    func testRunsForTheEstimateOrTwentyFiveMinutes() {
        let (t, _) = timer()
        let start = Date(timeIntervalSince1970: 1_000)
        t.start(TaskItem(title: "A", createdAt: start, estimate: 45), now: start)
        XCTAssertEqual(t.session?.left(at: start), 45 * 60)
        t.start(TaskItem(title: "B", createdAt: start), now: start)
        XCTAssertEqual(t.session?.left(at: start.addingTimeInterval(60)), 24 * 60)
        XCTAssertEqual(t.session?.progress(at: start.addingTimeInterval(25 * 60)), 1)
        XCTAssertEqual(t.session?.left(at: start.addingTimeInterval(30 * 60)), 0)
    }

    func testPauseHoldsTheTimeLeft() {
        let (t, _) = timer()
        let start = Date(timeIntervalSince1970: 1_000)
        t.start(TaskItem(title: "A", createdAt: start, estimate: 10), now: start)
        t.pause(now: start.addingTimeInterval(120))
        XCTAssertEqual(t.session?.left(at: start.addingTimeInterval(900)), 8 * 60)
        t.resume(now: start.addingTimeInterval(900))
        XCTAssertEqual(t.session?.left(at: start.addingTimeInterval(960)), 7 * 60)
    }

    func testFiveMoreMinutes() {
        let (t, _) = timer()
        let start = Date(timeIntervalSince1970: 1_000)
        t.start(TaskItem(title: "A", createdAt: start, estimate: 5), now: start)
        t.extend(now: start.addingTimeInterval(60))
        XCTAssertEqual(t.session?.left(at: start.addingTimeInterval(60)), 9 * 60)
        // Run out, five more from now, and the bar starts again.
        let late = start.addingTimeInterval(3600)
        t.extend(now: late)
        XCTAssertEqual(t.session?.left(at: late), 5 * 60)
        XCTAssertEqual(t.session?.progress(at: late), 0)
    }

    func testSessionCarriesOverARelaunch() {
        let (t, defaults) = timer()
        let task = TaskItem(title: "A", createdAt: Date())
        t.start(task)
        XCTAssertTrue(FocusTimer(defaults: defaults, notifies: false).isFocusing(on: task.id))
        t.stop()
        XCTAssertNil(FocusTimer(defaults: defaults, notifies: false).session)
    }

    func testClock() {
        XCTAssertEqual(TimeInterval(25 * 60).clock, "25:00")
        XCTAssertEqual(TimeInterval(59.2).clock, "01:00")
        XCTAssertEqual(TimeInterval(3_725).clock, "1:02:05")
    }
}
