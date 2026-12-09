import XCTest

/// Gazza in his Christmas costume on every screen that has a drawn picture of him: for
/// reviewing the costumes. Demo data only.
@MainActor
final class ChristmasScreenshots: XCTestCase {
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-gazzaCostume", "christmas", "-appearance", "light"] + arguments
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testChristmasCostumes() {
        let states: [(String, [String])] = [
            ("xmas-01-today", []),
            ("xmas-02-crowded", ["-FinitoCrowded"]),
            ("xmas-03-finale", ["-FinitoFinale"]),
            ("xmas-04-empty", ["-FinitoEmpty"]),
            ("xmas-05-cleared", ["-FinitoCleared"]),
        ]
        for (name, arguments) in states {
            let app = launch(arguments)
            XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 10))
            shot(app, name)
            app.terminate()
        }

        let app = launch([])
        XCTAssertTrue(app.buttons["completedTasksButton"].waitForExistence(timeout: 10))
        app.buttons["completedTasksButton"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["weekSummary"].waitForExistence(timeout: 5))
        shot(app, "xmas-06-completed")
        app.swipeUp()
        shot(app, "xmas-07-completed-lower")
        app.terminate()

        let trash = launch(["-FinitoEmptyTrash"])
        XCTAssertTrue(trash.buttons["trashButton"].waitForExistence(timeout: 10))
        trash.buttons["trashButton"].tap()
        shot(trash, "xmas-08-trash-empty")
        trash.terminate()

        let focus = launch([])
        let chip = focus.buttons["focusChip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        shot(focus, "xmas-09-focus")
        focus.terminate()
    }
}
