import XCTest

@MainActor
final class DeletedTasksUITests: XCTestCase {
    private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoHoldUndo", "-appearance", "light"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["deletedTasksButton"].waitForExistence(timeout: 10))
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testEmptyTodayAndEmptyBinInBothAppearances() {
        for appearance in ["light", "dark"] {
            let app = launch(["-FinitoEmpty", "-appearance", appearance])
            XCTAssertTrue(app.staticTexts["workbenchStatus"].waitForExistence(timeout: 5))
            capture(app, "empty-today-trousers-\(appearance)")
            app.buttons["deletedTasksButton"].tap()
            XCTAssertTrue(app.staticTexts["No tasks in the bin"].waitForExistence(timeout: 5))
            capture(app, "deleted-empty-\(appearance)")
            app.terminate()
        }
    }

    func testDeletedTaskCanBeRestoredFromThePage() {
        let app = launch()
        let task = app.buttons["complete-Call Mom"]
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: app.frame.width - 45, dy: task.frame.midY))
            .press(forDuration: 0.01,
                   thenDragTo: origin.withOffset(CGVector(dx: app.frame.width - 305, dy: task.frame.midY)),
                   withVelocity: XCUIGestureVelocity(rawValue: 700), thenHoldForDuration: 0)
        XCTAssertTrue(app.buttons["undoButton"].waitForExistence(timeout: 5))
        app.buttons["deletedTasksButton"].tap()
        XCTAssertTrue(app.otherElements["deletedTasksHeader"].waitForExistence(timeout: 5))
        let restore = app.buttons["restore-Call Mom"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        capture(app, "deleted-one-light")
        restore.tap()
        XCTAssertTrue(app.staticTexts["No tasks in the bin"].waitForExistence(timeout: 5))
        capture(app, "deleted-empty-light")
        app.buttons["Today"].tap()
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        XCTAssertEqual(task.value as? String, "Up next")
        app.terminate()
    }

    func testDeletedPageSupportsLongTitlesAndRestoreInBothAppearances() {
        for appearance in ["light", "dark"] {
            let app = launch(["-FinitoDeletedDemo", "-appearance", appearance])
            app.buttons["deletedTasksButton"].tap()
            let first = app.buttons["restore-Book a table for Friday"]
            XCTAssertTrue(first.waitForExistence(timeout: 5))
            capture(app, "deleted-populated-\(appearance)")
            first.tap()
            XCTAssertTrue(app.descendants(matching: .any)["taskRestoredStatus"].waitForExistence(timeout: 5))
            XCTAssertFalse(first.exists)
            XCTAssertTrue(app.buttons["restore-Pick up a parcel"].exists)
            app.buttons["Today"].tap()
            XCTAssertTrue(app.buttons["complete-Book a table for Friday"].waitForExistence(timeout: 5))
            app.terminate()
        }
    }
}
