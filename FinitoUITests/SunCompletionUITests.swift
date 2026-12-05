import XCTest

@MainActor
final class SunCompletionUITests: XCTestCase {
    private func count(_ value: Int, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@",
                                         "completedTasksButton", "Completed tasks, \(value) completed today")).firstMatch
    }

    func testHoldCancelCompletionAndUndoInBothAppearances() {
        for appearance in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["-FinitoDemo", "-FinitoHoldUndo", "-appearance", appearance]
            app.launch()
            let first = app.buttons["complete-Call Mom"]
            XCTAssertTrue(first.waitForExistence(timeout: 10))
            first.press(forDuration: 0.25)
            XCTAssertTrue(first.exists, "A short hold must leave the task open")
            XCTAssertTrue(count(3, in: app).exists)

            first.press(forDuration: 0.95)
            XCTAssertTrue(first.waitForNonExistence(timeout: 4))
            XCTAssertTrue(count(4, in: app).waitForExistence(timeout: 4))
            let undo = app.buttons["undoButton"]
            XCTAssertTrue(undo.waitForExistence(timeout: 3))
            undo.tap()
            XCTAssertTrue(first.waitForExistence(timeout: 4))
            XCTAssertTrue(count(3, in: app).waitForExistence(timeout: 3))
            first.press(forDuration: 0.95)
            XCTAssertTrue(first.waitForNonExistence(timeout: 4))
            XCTAssertTrue(count(4, in: app).waitForExistence(timeout: 4))

            let regular = app.buttons["complete-Do laundry"]
            XCTAssertTrue(regular.waitForExistence(timeout: 3))
            regular.press(forDuration: 0.95)
            XCTAssertTrue(regular.waitForNonExistence(timeout: 4))
            XCTAssertTrue(count(5, in: app).waitForExistence(timeout: 4))
            app.terminate()
        }
    }
}
