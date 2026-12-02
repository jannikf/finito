import XCTest

@MainActor
final class FinitoUITests: XCTestCase {
    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    private func tray(_ app: XCUIApplication, _ count: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@",
                                         "todayTray", "Today’s tray, \(count) done today")).firstMatch
    }

    /// Gazza's reaction to a finished task or a crowded list. (The cleared list's reaction stays.)
    private func moment(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "label IN %@",
            ["One down. I’ll allow it.", "Ten tasks?! Have mercy!"]
        )).firstMatch
    }

    /// Taps Gazza's moment away if it's showing.
    private func dismissMoment(_ app: XCUIApplication) {
        let m = moment(app)
        if m.exists { m.tap() }
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: m)
        wait(for: [gone], timeout: 4)
    }

    /// The + adds an empty row to the list with the keyboard up; an empty Return takes it away.
    func testPlusAddsARowToType() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()
        Thread.sleep(forTimeInterval: 1.5)

        app.buttons["addTaskButton"].tap()
        let field = app.textFields["addTaskField"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 2), "the field should take the keyboard")
        Thread.sleep(forTimeInterval: 0.6)
        field.typeText("Buy flowers\n")
        XCTAssertTrue(app.buttons["complete-Buy flowers"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 0.8)
        field.typeText("\n") // empty Return: the row goes away
        XCTAssertFalse(field.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["complete-Buy flowers"].exists)
    }

    /// Return keeps the typing row for the next task. Tapping a task's circle straight after
    /// must finish it the first time.
    func testFirstTapFinishesATaskJustAdded() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoEmpty"]
        app.launch()
        Thread.sleep(forTimeInterval: 1.5)

        app.buttons["addTaskButton"].tap()
        let field = app.textFields["addTaskField"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 0.6)
        field.typeText("First task\n")

        let complete = app.buttons["complete-First task"]
        XCTAssertTrue(complete.waitForExistence(timeout: 2))
        complete.tap()
        XCTAssertTrue(tray(app, 1).waitForExistence(timeout: 3), "one tap should finish the task")
    }

    /// Finishing a task flies a tile into the tray. The list stays: no full-screen reaction.
    func testFinishingATaskKeepsTheList() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()

        let first = app.buttons["complete-Call Mom"]
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        first.tap()
        XCTAssertTrue(tray(app, 4).waitForExistence(timeout: 3), "the tile lands in the tray")
        XCTAssertTrue(app.buttons["complete-Book a haircut"].exists, "the list stays on screen")
        XCTAssertFalse(app.descendants(matching: .any)["One down. I’ll allow it."].exists)
        shot(app, "task-finished")
    }

    func testFinishUndoClearAndReopenTray() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()

        // Add two tasks in one pass; keyboard stays up between them.
        let field = app.textFields["addTaskField"]
        app.buttons["addTaskButton"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.typeText("Buy milk\n")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "keyboard should stay open after Return")
        field.typeText("Water plants\n")
        XCTAssertTrue(app.buttons["complete-Water plants"].waitForExistence(timeout: 2), "new task scrolled into view")
        shot(app, "1-added")
        field.typeText("\n") // empty Return dismisses the keyboard
        XCTAssertFalse(app.keyboards.firstMatch.waitForExistence(timeout: 1))

        // File the first task.
        app.buttons["complete-Call Mom"].tap()
        Thread.sleep(forTimeInterval: 0.22)
        shot(app, "2-midflight")
        XCTAssertTrue(tray(app, 4).waitForExistence(timeout: 3))
        dismissMoment(app)
        XCTAssertFalse(app.buttons["complete-Call Mom"].exists)
        shot(app, "3-filed")

        // Undo puts it back on top.
        app.buttons["undoButton"].tap()
        XCTAssertTrue(tray(app, 3).waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["complete-Call Mom"].waitForExistence(timeout: 2))

        // File everything.
        let titles = ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday", "Return library books", "Buy milk", "Water plants"]
        for title in titles {
            let b = app.buttons["complete-\(title)"]
            XCTAssertTrue(b.waitForExistence(timeout: 3), title)
            b.tap()
            Thread.sleep(forTimeInterval: 0.6)
            if title != titles.last { dismissMoment(app) }
        }
        XCTAssertTrue(tray(app, 10).waitForExistence(timeout: 3))
        let status = app.staticTexts["workbenchStatus"]
        XCTAssertTrue(status.waitForExistence(timeout: 3))
        XCTAssertEqual(status.label, "All done!")
        shot(app, "4-cleared")

        app.buttons["undoButton"].tap()
        XCTAssertTrue(tray(app, 9).waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["complete-Water plants"].exists)
        XCTAssertFalse(app.staticTexts["workbenchStatus"].exists)
        app.buttons["complete-Water plants"].tap()
        XCTAssertTrue(tray(app, 10).waitForExistence(timeout: 3))
        dismissMoment(app)

        // Today's tray (swipe right from Today), and an earlier day from it.
        app.swipeRight()
        let summary = app.staticTexts["todayTraySummary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 2))
        XCTAssertEqual(summary.label, "10 done today")
        XCTAssertTrue(app.descendants(matching: .any)["Water plants, done"].exists)
        shot(app, "5-tray")
        // The week strip: yesterday is the right-most day.
        let week = app.buttons.matching(identifier: "pastDay")
        XCTAssertTrue(week.firstMatch.waitForExistence(timeout: 2))
        let yesterday = week.element(boundBy: week.count - 1)
        if !yesterday.isHittable { app.swipeUp() }
        shot(app, "6-earlier")
        yesterday.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pastDayHeader"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["Renew passport photo, done"].waitForExistence(timeout: 3))
        shot(app, "7-past-tray-detail")
        app.buttons["Back"].tap()
        XCTAssertTrue(summary.waitForExistence(timeout: 2))

        // Every earlier day, by month.
        let allDays = app.buttons["allDays"]
        if !allDays.isHittable { app.swipeUp() }
        allDays.tap()
        XCTAssertTrue(app.descendants(matching: .any)["allDaysHeader"].waitForExistence(timeout: 2))
        shot(app, "8-all-days")
        app.buttons.matching(identifier: "historyDay").firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["Renew passport photo, done"].waitForExistence(timeout: 3))
        app.buttons["Back"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["allDaysHeader"].waitForExistence(timeout: 2))
        app.buttons["Back"].tap()
        XCTAssertTrue(summary.waitForExistence(timeout: 2))
        app.buttons["Today"].tap()
        Thread.sleep(forTimeInterval: 0.8) // let the page slide back to Today

        app.buttons["addTaskButton"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.typeText("One more thing\n")
        XCTAssertTrue(app.buttons["complete-One more thing"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["workbenchStatus"].exists)
        XCTAssertTrue(tray(app, 10).exists)
    }

    /// With nothing finished, today's tray says so; the header icon opens the same page.
    func testEmptyTray() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoEmpty"]
        app.launch()

        XCTAssertTrue(tray(app, 0).waitForExistence(timeout: 3))
        app.swipeRight()
        let summary = app.staticTexts["todayTraySummary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 2))
        XCTAssertEqual(summary.label, "Nothing done yet")
        XCTAssertFalse(app.buttons.matching(identifier: "pastDay").firstMatch.exists)
        shot(app, "empty-tray")
        app.buttons["Today"].tap()
        Thread.sleep(forTimeInterval: 0.8) // let the page slide back to Today

        // The icon in the header goes to the same page.
        tray(app, 0).tap()
        XCTAssertTrue(summary.waitForExistence(timeout: 2))
        app.buttons["Today"].tap()
        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 2))
    }

    /// Settings: the toggles, the appearance choice and the app icon sheet.
    func testSettings() {
        let app = XCUIApplication()
        // No launch arguments for these settings: they would pin the values and block the taps.
        app.launchArguments = ["-FinitoDemo"]
        app.launch()

        app.buttons["Settings"].tap()
        let sound = app.descendants(matching: .any)["soundToggle"]
        XCTAssertTrue(sound.waitForExistence(timeout: 3))
        let before = sound.value as? String
        sound.tap()
        XCTAssertNotEqual(sound.value as? String, before, "the toggle flips")
        sound.tap()
        XCTAssertEqual(sound.value as? String, before)

        let dark = app.buttons["appearance-dark"]
        XCTAssertTrue(dark.exists)
        dark.tap()
        XCTAssertTrue(dark.isSelected)
        XCTAssertFalse(app.buttons["appearance-system"].isSelected)
        app.buttons["appearance-system"].tap()
        XCTAssertTrue(app.buttons["appearance-system"].isSelected)

        app.buttons["appIconRow"].tap()
        XCTAssertTrue(app.buttons["Mozzarella"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["Pomodoro"].isSelected)
        app.buttons["Mozzarella"].tap()
        XCTAssertTrue(app.buttons["Mozzarella"].isSelected)
        app.buttons["closeIconPicker"].tap()
        XCTAssertFalse(app.buttons["Mozzarella"].waitForExistence(timeout: 1))
        XCTAssertEqual(app.buttons["appIconRow"].value as? String, "Pomodoro", "closing the sheet keeps the icon")

        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 2))
    }

    /// A failed icon change shows the sketch alert, and OK dismisses it.
    func testIconErrorAlert() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoIconError"]
        app.launch()

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["Couldn’t change the app icon"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Try choosing an app icon again."].exists)
        app.buttons["alertOK"].tap()
        XCTAssertFalse(app.staticTexts["Couldn’t change the app icon"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["appIconRow"].isHittable)
    }
}
