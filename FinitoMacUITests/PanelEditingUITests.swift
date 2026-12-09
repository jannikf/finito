import CoreGraphics
import XCTest

@MainActor
final class PanelEditingUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoShowPanel", "-panelPinned", "YES"]
        app.launch()
        return app
    }

    /// Window-only captures keep review images limited to disposable demo content.
    func testNotebookScreens() throws {
        let app = launch()
        let completed = app.buttons["completedTasksButton"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10))
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.dialogs.firstMatch.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capture("mac-today")
        completed.click()
        XCTAssertTrue(app.descendants(matching: .any)["weekSummary"].waitForExistence(timeout: 5))
        capture("mac-completed")
        app.buttons["Back"].click()
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.click()
        XCTAssertTrue(app.descendants(matching: .any)["Reveal delay"].waitForExistence(timeout: 5))
        capture("mac-settings")
        app.terminate()
    }

    /// The README's Mac screenshots: Today and Completed, in Gazza's usual clothes.
    func testReleaseScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoShowPanel", "-panelPinned", "YES",
                               "-gazzaCostume", "none", "-appearance", "light"]
        app.launch()
        let completed = app.buttons["completedTasksButton"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10))
        func capture(_ name: String) {
            Thread.sleep(forTimeInterval: 2.5)
            let attachment = XCTAttachment(screenshot: app.dialogs.firstMatch.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capture("mac-today")
        completed.click()
        XCTAssertTrue(app.descendants(matching: .any)["weekSummary"].waitForExistence(timeout: 5))
        capture("mac-completed")
        app.terminate()
    }

    /// Completed before anything is finished today: Gazza conducts on the week's card, as on
    /// the iPhone.
    func testCompletedWithNothingToday() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoNothingToday", "-FinitoShowPanel", "-panelPinned", "YES"]
        app.launch()
        let completed = app.buttons["completedTasksButton"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10))
        completed.click()
        XCTAssertTrue(app.descendants(matching: .any)["weekSummary"].waitForExistence(timeout: 5))
        let attachment = XCTAttachment(screenshot: app.dialogs.firstMatch.screenshot())
        attachment.name = "mac-completed-nothing-today"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.terminate()
    }

    /// Hovering Up Next shows its bin; the Focus chip in the card's corner must stay clear of it.
    func testUpNextHoverKeepsFocusClearOfTheBin() throws {
        let app = launch()
        let upNext = app.buttons.matching(NSPredicate(format: "value BEGINSWITH 'Up next'")).firstMatch
        XCTAssertTrue(upNext.waitForExistence(timeout: 10))
        // Let the panel settle, or the first hover can land before the row tracks the pointer.
        Thread.sleep(forTimeInterval: 1)
        app.buttons["addTaskButton"].hover()
        upNext.hover()
        let trash = app.buttons["rowTrash"]
        let focus = app.buttons["focusChip"]
        XCTAssertTrue(trash.waitForExistence(timeout: 3))
        XCTAssertTrue(focus.exists)
        Thread.sleep(forTimeInterval: 0.4)
        let attachment = XCTAttachment(screenshot: app.dialogs.firstMatch.screenshot())
        attachment.name = "mac-upnext-hover"
        attachment.lifetime = .keepAlways
        add(attachment)
        // The chip's frame includes room for taps above and below it; compare what is drawn.
        let chip = focus.frame.insetBy(dx: 0, dy: 8)
        XCTAssertFalse(chip.intersects(trash.frame), "Focus \(chip) overlaps the bin \(trash.frame)")
        // Focus sits in the card's bottom corner, and plan-or-repeat beside the bin.
        let schedule = app.buttons["repeatButton"]
        XCTAssertTrue(schedule.exists)
        XCTAssertFalse(chip.intersects(schedule.frame))
        XCTAssertGreaterThan(chip.midY, trash.frame.maxY, "Focus should be below the hover tools")
        app.terminate()
    }

    /// The schedule button opens Plan; "On a day" opens the notebook calendar, and picking a
    /// day there plans the task off Today.
    func testScheduleButtonPlansADayFromTheCalendar() throws {
        let app = launch()
        let task = app.buttons["Do laundry"]
        XCTAssertTrue(task.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        app.buttons["addTaskButton"].hover()
        task.hover()
        let schedule = app.buttons["repeatButton"]
        XCTAssertTrue(schedule.waitForExistence(timeout: 3))
        schedule.click()
        let onADay = app.buttons["On a day"]
        XCTAssertTrue(onADay.waitForExistence(timeout: 3))
        onADay.click()
        let calendar = app.descendants(matching: .any)["planDay"]
        XCTAssertTrue(calendar.waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 0.4)
        let attachment = XCTAttachment(screenshot: app.popovers.firstMatch.screenshot())
        attachment.name = "mac-plan-calendar"
        attachment.lifetime = .keepAlways
        add(attachment)
        // A week out is chosen to start; the next month's arrow, then any open day, plans it.
        calendar.buttons["Next month"].click()
        let day = calendar.buttons.matching(NSPredicate(format: "isEnabled == true AND label CONTAINS ' '")).element(boundBy: 10)
        XCTAssertTrue(day.waitForExistence(timeout: 2))
        day.click()
        XCTAssertTrue(app.buttons["Do laundry"].waitForNonExistence(timeout: 3), "the task should leave Today")
        app.terminate()
    }

    /// The faint outline round a title being renamed.
    func testRenameOutlineScreenshot() throws {
        let app = launch()
        let task = app.buttons["Book a haircut"]
        XCTAssertTrue(task.waitForExistence(timeout: 10))
        task.click()
        XCTAssertTrue(app.textFields["Task"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 0.4)
        let attachment = XCTAttachment(screenshot: app.dialogs.firstMatch.screenshot())
        attachment.name = "mac-rename-outline"
        attachment.lifetime = .keepAlways
        add(attachment)
        app.typeKey(.escape, modifierFlags: [])
        app.terminate()
    }

    func testSingleClickEditsWithCaretAtEndAndClickOutsideSaves() throws {
        let app = launch()

        // One click opens the editor, and it stays open.
        let task = app.buttons["Book a haircut"]
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        task.click()
        let editor = app.textFields["Task"]
        XCTAssertTrue(editor.waitForExistence(timeout: 2), "single click should open the editor")
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertTrue(editor.exists, "editor must not close by itself")

        // The caret is at the end, so typing appends rather than replacing the text.
        editor.typeText(" and a shave")

        // Clicking elsewhere in the panel ends the edit and keeps the change.
        app.buttons["addTaskButton"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).click()
        XCTAssertTrue(app.buttons["Book a haircut and a shave"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.textFields["Task"].exists, "editor should close after clicking outside")

        // The add field takes text on the first click and keeps focus for the next one.
        app.buttons["addTaskButton"].click()
        let addField = app.textFields["addTaskField"]
        XCTAssertTrue(addField.waitForExistence(timeout: 2))
        addField.typeText("Buy stamps\r")
        addField.typeText("Water plants\r")
        XCTAssertTrue(app.buttons["Buy stamps"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["Water plants"].waitForExistence(timeout: 2))
        app.terminate()
    }

    /// A click finishes a task, which moves under the list; a click there brings it back. The
    /// list stays: no full-screen reaction.
    func testFinishingATaskKeepsTheList() throws {
        let app = launch()
        let complete = app.buttons["Complete Book a haircut"]
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        complete.click()
        XCTAssertTrue(app.descendants(matching: .any)["Completed tasks, 4 completed today"].waitForExistence(timeout: 3))
        let done = app.buttons["done-Book a haircut"]
        XCTAssertTrue(done.waitForExistence(timeout: 3), "it waits under the list")
        done.click()
        XCTAssertTrue(app.descendants(matching: .any)["Completed tasks, 3 completed today"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Complete Book a haircut"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Do laundry"].exists, "the list stays on screen")
        XCTAssertTrue(app.buttons["addTaskButton"].exists, "Gazza never blocks the controls")
        app.terminate()
    }

    /// Return keeps an empty row for the next task. Clicking a task's circle straight after
    /// must finish it the first time, even though that click also ends typing.
    func testFirstClickFinishesATaskJustAdded() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoEmpty", "-FinitoShowPanel", "-panelPinned", "YES"]
        app.launch()
        let add = app.buttons["addTaskButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.click()
        let field = app.textFields["addTaskField"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        field.typeText("First task\r")

        let complete = app.buttons["Complete First task"]
        XCTAssertTrue(complete.waitForExistence(timeout: 2))
        complete.click()
        XCTAssertTrue(app.descendants(matching: .any)["Completed tasks, 1 completed today"].waitForExistence(timeout: 3),
                      "one click should finish the task")
        app.terminate()
    }

    func testEditingUpNextDoesNotMoveTheList() throws {
        let app = launch()
        let upNext = app.buttons["Call Mom"]
        let below = app.buttons["Book a haircut"]
        XCTAssertTrue(upNext.waitForExistence(timeout: 5))
        let before = below.frame.minY

        upNext.click()
        XCTAssertTrue(app.textFields["Task"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertEqual(below.frame.minY, before, accuracy: 0.5, "rows below Up Next must not shift")

        app.typeKey(.escape, modifierFlags: [])
        Thread.sleep(forTimeInterval: 0.3)
        XCTAssertEqual(below.frame.minY, before, accuracy: 0.5)
        app.terminate()
    }

    /// Hovers a title and holds still briefly, so the I-beam cursor can be checked by eye.
    func testHoverOverTitle() throws {
        let app = launch()
        let title = app.buttons["Do laundry"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        // Before the panel has been clicked (Finito not active)…
        title.hover()
        Thread.sleep(forTimeInterval: 3)
        // …and after clicking into it.
        app.buttons["addTaskButton"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).click()
        app.buttons["Book a haircut"].hover()
        Thread.sleep(forTimeInterval: 0.5)
        title.hover()
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(title.exists)
        app.terminate()
    }

    /// Holds still before and during an edit of Up Next, so the text position can be
    /// measured pixel by pixel from screen captures.
    func testUpNextEditForMeasurement() throws {
        let app = launch()
        let upNext = app.buttons["Call Mom"]
        XCTAssertTrue(upNext.waitForExistence(timeout: 5))
        app.buttons["addTaskButton"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).click() // make the panel key, so only the edit changes
        Thread.sleep(forTimeInterval: 2)
        upNext.click()
        XCTAssertTrue(app.textFields["Task"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 2)
        // Then a regular row.
        app.typeKey(.escape, modifierFlags: [])
        Thread.sleep(forTimeInterval: 2)
        app.buttons["Book a haircut"].click()
        XCTAssertTrue(app.textFields["Task"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 2)
        app.terminate()
    }
    func testDragReordersTasks() throws {
        try XCTSkipUnless(CGPreflightPostEventAccess(), "the test runner needs Accessibility access to move the pointer")
        let app = launch()
        let moving = app.buttons["Do laundry"]
        let target = app.buttons["Book a haircut"]
        XCTAssertTrue(moving.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(moving.frame.minY, target.frame.minY)

        // XCUI's own drag doesn't reach SwiftUI gestures in the panel, so move the real pointer.
        realDrag(from: CGPoint(x: moving.frame.midX, y: moving.frame.midY),
                 to: CGPoint(x: target.frame.midX, y: target.frame.minY))
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertLessThan(moving.frame.minY, target.frame.minY, "dragged task should now sit above the target")
        XCTAssertFalse(app.textFields["Task"].exists, "a drag must not open the editor")
        app.terminate()
    }

    /// Presses, drags in small steps and releases the pointer, like a person would.
    private func realDrag(from: CGPoint, to: CGPoint) {
        func post(_ type: CGEventType, _ p: CGPoint) {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .left)?
                .post(tap: .cghidEventTap)
        }
        post(.mouseMoved, from)
        Thread.sleep(forTimeInterval: 0.3)
        post(.leftMouseDown, from)
        Thread.sleep(forTimeInterval: 0.15)
        for step in 1...30 {
            let f = CGFloat(step) / 30
            post(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f))
            Thread.sleep(forTimeInterval: 0.02)
        }
        Thread.sleep(forTimeInterval: 0.3)
        post(.leftMouseUp, to)
    }
}
