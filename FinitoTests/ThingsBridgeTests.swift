import XCTest
@testable import Finito

/// Send to Things (#13): the things:///add link.
@MainActor
final class ThingsBridgeTests: XCTestCase {
    private func query(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    func testTodaysTask() {
        let url = ThingsBridge.addURL(for: TaskItem(title: "Buy milk", createdAt: Date()))
        XCTAssertTrue(url.absoluteString.hasPrefix("things:///add?"))
        XCTAssertEqual(query(url), ["title": "Buy milk", "when": "today"])
    }

    func testPlanAndEstimateComeAlong() {
        var task = TaskItem(title: "Write report", createdAt: Date())
        task.plan = .day("2026-12-24")
        task.estimate = 120
        let q = query(ThingsBridge.addURL(for: task))
        XCTAssertEqual(q["when"], "2026-12-24")
        XCTAssertNotNil(q["notes"])
        task.plan = .someday
        XCTAssertEqual(query(ThingsBridge.addURL(for: task))["when"], "someday")
    }

    func testTitlesKeepTheirCharacters() {
        let title = "Tom & Jerry + 2 = fun? æøå #1"
        let url = ThingsBridge.addURL(for: TaskItem(title: title, createdAt: Date()))
        XCTAssertFalse(url.absoluteString.contains("+"), "a + would read as a space")
        XCTAssertEqual(query(url)["title"], title)
    }

    func testOnlyOwnTasksGo() {
        XCTAssertTrue(ThingsBridge.canSend(TaskItem(title: "A", createdAt: Date())))
        let reminder = TaskItem(title: "R", createdAt: Date(), reminder: ReminderLink(externalID: "x", dueDay: nil))
        XCTAssertFalse(ThingsBridge.canSend(reminder))
        var repeating = TaskItem(title: "Rent", createdAt: Date())
        repeating.recurrenceID = UUID()
        XCTAssertFalse(ThingsBridge.canSend(repeating))
    }
}
