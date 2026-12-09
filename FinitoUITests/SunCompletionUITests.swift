import XCTest

@MainActor
final class SunCompletionUITests: XCTestCase {
    private func count(_ value: Int, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@",
                                         "completedTasksButton", "Completed tasks, \(value) completed today")).firstMatch
    }

    /// A tap completes a task, and a tap on it under the list brings it back, in light and dark.
    func testTapCompletesAndBringsBackInBothAppearances() {
        for appearance in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["-FinitoDemo", "-appearance", appearance]
            app.launch()
            let first = app.buttons["complete-Call Mom"]
            XCTAssertTrue(first.waitForExistence(timeout: 10))
            XCTAssertTrue(count(3, in: app).exists)

            first.tap()
            XCTAssertTrue(first.waitForNonExistence(timeout: 4))
            XCTAssertTrue(count(4, in: app).waitForExistence(timeout: 4))
            let done = app.buttons["done-Call Mom"]
            XCTAssertTrue(done.waitForExistence(timeout: 3))
            done.tap()
            XCTAssertTrue(first.waitForExistence(timeout: 4))
            XCTAssertTrue(count(3, in: app).waitForExistence(timeout: 3))
            first.tap()
            XCTAssertTrue(first.waitForNonExistence(timeout: 4))
            XCTAssertTrue(count(4, in: app).waitForExistence(timeout: 4))

            let regular = app.buttons["complete-Do laundry"]
            XCTAssertTrue(regular.waitForExistence(timeout: 3))
            regular.tap()
            XCTAssertTrue(regular.waitForNonExistence(timeout: 4))
            XCTAssertTrue(count(5, in: app).waitForExistence(timeout: 4))
            app.terminate()
        }
    }
}
