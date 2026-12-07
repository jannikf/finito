import XCTest

/// Demo-only visual review artifacts. No local tasks or iCloud records are read or written.
@MainActor
final class RedesignScreenshots: XCTestCase {
    private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"] + arguments
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testTodayStates() {
        let states: [(String, [String])] = [
            ("01-today", ["-appearance", "light"]),
            ("02-crowded", ["-FinitoCrowded", "-appearance", "light"]),
            ("03-empty", ["-FinitoEmpty", "-appearance", "light"]),
            ("04-cleared", ["-FinitoCleared", "-appearance", "light"]),
            ("05-dark", ["-FinitoFinale", "-appearance", "dark"])
        ]
        for (name, arguments) in states {
            let app = launch(arguments)
            XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 10))
            shot(app, name)
            app.terminate()
        }
    }

    func testCompletedAndHistory() {
        let app = launch(["-appearance", "light"])
        let completed = app.buttons["completedTasksButton"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10))
        completed.tap()
        XCTAssertTrue(app.descendants(matching: .any)["completedTasksSummary"].waitForExistence(timeout: 5))
        shot(app, "06-completed")
        let earlier = app.buttons.matching(identifier: "pastDay").firstMatch
        if !earlier.isHittable { app.swipeUp() }
        XCTAssertTrue(earlier.waitForExistence(timeout: 5))
        earlier.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pastDayHeader"].waitForExistence(timeout: 5))
        shot(app, "07-day-detail")
        app.buttons["Back"].tap()
        let allDays = app.buttons["allDays"]
        // It can sit just over the bottom edge, where XCUITest still calls it hittable: scroll
        // until all of it is on screen. A tap while the page still coasts only stops it, so
        // wait for the link to stand still first.
        let bottom = app.windows.firstMatch.frame.maxY - 40
        for _ in 0..<3 where allDays.frame.maxY > bottom { app.swipeUp() }
        var last = allDays.frame
        for _ in 0..<20 {
            usleep(150_000)
            if allDays.frame == last { break }
            last = allDays.frame
        }
        allDays.tap()
        XCTAssertTrue(app.descendants(matching: .any)["allDaysHeader"].waitForExistence(timeout: 5))
        shot(app, "08-all-days")
        app.terminate()
    }

    func testSettingsIconsAndWelcome() {
        let app = launch(["-appearance", "light"])
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["soundToggle"].waitForExistence(timeout: 5))
        shot(app, "09-settings")
        let icon = app.buttons["appIconRow"]
        if !icon.isHittable { app.swipeUp() }
        icon.tap()
        XCTAssertTrue(app.buttons["Pomodoro"].waitForExistence(timeout: 5))
        shot(app, "10-icon-picker")
        app.buttons["closeIconPicker"].tap()
        let welcome = app.buttons["showWelcomeGuide"]
        if !welcome.isHittable { app.swipeUp() }
        welcome.tap()
        XCTAssertTrue(app.staticTexts["Plan."].waitForExistence(timeout: 5))
        shot(app, "11-welcome-plan")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Do."].waitForExistence(timeout: 5))
        shot(app, "12-welcome-do")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.staticTexts["Finito!"].waitForExistence(timeout: 5))
        shot(app, "13-welcome-finito")
        app.terminate()
    }
}
