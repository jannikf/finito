import XCTest

/// Opened up (iPad, or the Duo), tasks cross the fold: dragged onto Done today they're
/// finished, and a finished one dragged back onto Today is open again.
final class SpreadDragUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testDraggingAFinishedTaskBackReopensIt() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()
        guard app.staticTexts["Done today · 3"].waitForExistence(timeout: 5) else {
            throw XCTSkip("Only opened up, on a wide screen")
        }
        let finished = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Pick up dry cleaning'")).firstMatch
        let today = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Do laundry'")).firstMatch
        XCTAssertTrue(finished.exists && today.exists)
        let from = finished.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        let to = today.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 120))
        from.press(forDuration: 1.2, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.8)
        XCTAssertTrue(app.staticTexts["Done today · 2"].waitForExistence(timeout: 3))
    }

    func testDraggingATaskOntoDoneTodayFinishesIt() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()
        guard app.staticTexts["Done today · 3"].waitForExistence(timeout: 5) else {
            throw XCTSkip("Only opened up, on a wide screen")
        }
        let task = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Do laundry'")).firstMatch
        let donePage = app.staticTexts["Done today · 3"]
        XCTAssertTrue(task.exists)
        // Held by its title, not its circle (holding the circle finishes it the usual way).
        let from = task.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = donePage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: 400))
        from.press(forDuration: 1.0, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(app.staticTexts["Done today · 4"].waitForExistence(timeout: 4))
    }
}
