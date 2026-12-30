import XCTest

@MainActor
final class FinitoUITests: XCTestCase {
    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    private func completed(_ app: XCUIApplication, _ count: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label == %@",
                                         "completedTasksButton", "Completed tasks, \(count) completed today")).firstMatch
    }

    /// Reactions are passive header text; there is no modal to dismiss.
    private func dismissMoment(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["addTaskButton"].exists)
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 {
            if element.isHittable { return }
            app.swipeDown()
        }
    }

    /// Today's finished tasks sit at the foot of the list: scrolls down to one.
    private func revealBelow(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 {
            if element.isHittable { return }
            app.swipeUp()
        }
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

        // Done above the keyboard keeps what's typed and closes the row.
        app.buttons["addTaskButton"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 0.6)
        field.typeText("Post the letter")
        app.buttons["doneTypingButton"].tap()
        XCTAssertFalse(field.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["complete-Post the letter"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 2))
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
        XCTAssertTrue(completed(app, 1).waitForExistence(timeout: 3), "one tap should finish the task")
    }

    /// Finishing a task counts it and moves it under the list, struck through. The list stays:
    /// no full-screen reaction.
    func testFinishingATaskKeepsTheList() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()

        let first = app.buttons["complete-Call Mom"]
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        first.tap()
        XCTAssertTrue(completed(app, 4).waitForExistence(timeout: 3), "the completed count updates")
        XCTAssertTrue(app.buttons["done-Call Mom"].waitForExistence(timeout: 3), "it waits under the list")
        XCTAssertTrue(app.buttons["complete-Book a haircut"].exists, "the list stays on screen")
        XCTAssertTrue(app.buttons["addTaskButton"].exists, "the controls stay in reach")
        shot(app, "task-finished")
    }

    /// Hold a task and drag it onto the Up Next card: it takes the top spot, as on the Mac.
    func testHoldAndDragATaskToUpNext() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()

        let laundry = app.buttons["complete-Do laundry"]
        XCTAssertTrue(laundry.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["complete-Call Mom"].value as? String, "Up next")
        // Hold on the title, not the circle, then carry it slowly up over the card.
        let start = laundry.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 120, dy: 0))
        let card = app.buttons["complete-Call Mom"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 120, dy: 0))
        start.press(forDuration: 0.8, thenDragTo: card, withVelocity: 250, thenHoldForDuration: 0.6)

        XCTAssertTrue(app.buttons["complete-Do laundry"].waitForExistence(timeout: 2))
        let moved = NSPredicate(format: "value == %@", "Up next")
        expectation(for: moved, evaluatedWith: app.buttons["complete-Do laundry"])
        waitForExpectations(timeout: 3)
        XCTAssertNotEqual(app.buttons["complete-Call Mom"].value as? String, "Up next")
    }

    /// In a long list scrolled to the bottom, a task held at the top edge scrolls the list up
    /// by itself until it can land on Up Next.
    func testDraggingToTheTopEdgeScrollsUpToUpNext() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoLong"]
        app.launch()

        XCTAssertTrue(app.buttons["complete-Call Mom"].waitForExistence(timeout: 5))
        let last = app.buttons["complete-Errand 14"]
        for _ in 0..<4 where !last.isHittable { app.swipeUp() }
        XCTAssertTrue(last.isHittable)
        XCTAssertFalse(app.buttons["complete-Call Mom"].isHittable)

        let start = last.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 120, dy: 0))
        // Just inside the top of the list, under the header.
        let wordmark = app.descendants(matching: .any)["finitoWordmark"]
        let topEdge = wordmark.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
            .withOffset(CGVector(dx: 150, dy: 30))
        start.press(forDuration: 0.8, thenDragTo: topEdge, withVelocity: 600, thenHoldForDuration: 4)

        let moved = NSPredicate(format: "value == %@", "Up next")
        expectation(for: moved, evaluatedWith: app.buttons["complete-Errand 14"])
        waitForExpectations(timeout: 3)
        XCTAssertNotEqual(app.buttons["complete-Call Mom"].value as? String, "Up next")
    }

    /// Return on the empty typing row ends adding, each time: the row and keyboard go and
    /// the app carries on (#75).
    func testReturnOnTheEmptyRowEndsAdding() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()
        let field = app.textFields["addTaskField"]
        for typed in ["", "Buy milk\n", "Water plants\nPost a letter\n"] {
            app.buttons["addTaskButton"].tap()
            XCTAssertTrue(field.waitForExistence(timeout: 3))
            field.typeText(typed + "\n")
            XCTAssertTrue(field.waitForNonExistence(timeout: 3), "the typing row closes")
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 3), "the keyboard goes")
            XCTAssertEqual(app.state, .runningForeground)
        }
        XCTAssertTrue(app.buttons["complete-Buy milk"].exists)
    }

    func testFinishBringBackClearAndOpenCompleted() {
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

        // File the first task, even after entry scrolled to the bottom, then bring it back
        // from under the list: it goes back at the end, not to Up Next.
        reveal(app.buttons["complete-Call Mom"], in: app)
        app.buttons["complete-Call Mom"].tap()
        XCTAssertTrue(completed(app, 4).waitForExistence(timeout: 3))
        let doneCall = app.buttons["done-Call Mom"]
        revealBelow(doneCall, in: app)
        doneCall.tap()
        XCTAssertTrue(completed(app, 3).waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["complete-Call Mom"].waitForExistence(timeout: 2))
        XCTAssertNotEqual(app.buttons["complete-Call Mom"].value as? String, "Up next")

        // File everything.
        let titles = ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday", "Return library books", "Buy milk", "Water plants"]
        for title in titles {
            let b = app.buttons["complete-\(title)"]
            reveal(b, in: app)
            XCTAssertTrue(b.waitForExistence(timeout: 3), title)
            b.tap()
            Thread.sleep(forTimeInterval: 0.6)
            if title != titles.last { dismissMoment(app) }
        }
        let status = app.staticTexts["workbenchStatus"]
        XCTAssertTrue(status.waitForExistence(timeout: 3))
        XCTAssertEqual(status.label, "All done!")
        // "All done!" leaves the finished tasks out; the Completed icon lists them, and one
        // can be put back from there.
        XCTAssertFalse(app.buttons["done-Water plants"].exists)
        app.buttons["completedTasksButton"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["todayFinished"].waitForExistence(timeout: 3))
        let reopenWater = app.buttons["Reopen Water plants"]
        if !reopenWater.isHittable { app.swipeUp() }
        reopenWater.tap()
        XCTAssertTrue(app.descendants(matching: .any)["todayFinished"].waitForNonExistence(timeout: 3))
        app.buttons["Today"].firstMatch.tap()
        XCTAssertTrue(app.buttons["complete-Water plants"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["workbenchStatus"].exists)
        app.buttons["complete-Water plants"].tap()
        XCTAssertTrue(completed(app, 10).waitForExistence(timeout: 3))
        shot(app, "4-cleared")
        dismissMoment(app)

        // Completed (swipe left from Today): the week as a chart, today's bar counting all
        // ten, and an earlier day from it.
        app.swipeLeft()
        let summary = app.descendants(matching: .any)["weekSummary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["Today, 10 finished"].exists)
        shot(app, "5-tray")
        // The first previous-day link is yesterday.
        let week = app.buttons.matching(identifier: "pastDay")
        XCTAssertTrue(week.firstMatch.waitForExistence(timeout: 2))
        let yesterday = week.firstMatch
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
        XCTAssertTrue(completed(app, 10).exists)
    }

    /// With nothing finished, completed work says so; the header icon opens the same page.
    func testEmptyTray() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoEmpty"]
        app.launch()

        XCTAssertTrue(completed(app, 0).waitForExistence(timeout: 3))
        app.swipeLeft()
        let summary = app.descendants(matching: .any)["completedTasksSummary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 2))
        XCTAssertEqual(summary.label, "Nothing completed yet")
        XCTAssertFalse(app.buttons.matching(identifier: "pastDay").firstMatch.exists)
        shot(app, "empty-tray")
        app.buttons["Today"].tap()
        Thread.sleep(forTimeInterval: 0.8) // let the page slide back to Today

        // The icon in the header goes to the same page.
        completed(app, 0).tap()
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

    func testAllGazzaIconOptions() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo"]
        app.launch()
        app.buttons["Settings"].tap()
        app.buttons["appIconRow"].tap()
        let choices = app.scrollViews["appIconChoices"]
        XCTAssertTrue(choices.waitForExistence(timeout: 3))
        for name in ["Diva", "Tomato", "Royalty", "Espresso", "Curtain Call", "Masterpiece"] {
            let option = app.buttons[name]
            for _ in 0..<4 {
                if option.isHittable { break }
                choices.swipeUp()
            }
            XCTAssertTrue(option.isHittable, "Icon option should be reachable: \(name)")
            option.tap()
            XCTAssertTrue(option.isSelected)
        }
        shot(app, "gazza-icon-options")
        app.buttons["closeIconPicker"].tap()
        XCTAssertTrue(app.buttons["appIconRow"].isHittable)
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
        // The icon row sits below the fold; the page still scrolls to it once the alert is gone.
        app.swipeUp()
        XCTAssertTrue(app.buttons["appIconRow"].isHittable)
    }
}
