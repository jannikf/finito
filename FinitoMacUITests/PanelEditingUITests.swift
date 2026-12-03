import CoreGraphics
import XCTest

@MainActor
final class PanelEditingUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoShowPanel", "-panelPinned", "YES", "-deleteHoldSeconds", "3"]
        app.launch()
        return app
    }

    /// Window-only captures keep review images limited to disposable demo content.
    func testNotebookScreens() throws {
        let app = launch()
        let completed = app.buttons["completedTasksButton"]
        XCTAssertTrue(completed.waitForExistence(timeout: 10))
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capture("mac-today")
        completed.click()
        XCTAssertTrue(app.descendants(matching: .any)["completedTasksSummary"].waitForExistence(timeout: 5))
        capture("mac-completed")
        app.buttons["Back"].click()
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.click()
        XCTAssertTrue(app.descendants(matching: .any)["Reveal delay"].waitForExistence(timeout: 5))
        capture("mac-settings")
        app.terminate()
    }

    func testSingleClickEditsWithCaretAtEndAndClickOutsideSaves() throws {
        let app = launch()

        // One click opens the editor, and it stays open.
        let task = app.staticTexts["Book a haircut"]
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        task.click()
        let editor = app.textFields["Task"]
        XCTAssertTrue(editor.waitForExistence(timeout: 2), "single click should open the editor")
        Thread.sleep(forTimeInterval: 0.8)
        XCTAssertTrue(editor.exists, "editor must not close by itself")

        // The caret is at the end, so typing appends rather than replacing the text.
        editor.typeText(" on Friday")

        // Clicking elsewhere in the panel ends the edit and keeps the change.
        app.buttons["addTaskButton"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).click()
        XCTAssertTrue(app.staticTexts["Book a haircut on Friday"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.textFields["Task"].exists, "editor should close after clicking outside")

        // The add field takes text on the first click and keeps focus for the next one.
        app.buttons["addTaskButton"].click()
        let addField = app.textFields["addTaskField"]
        XCTAssertTrue(addField.waitForExistence(timeout: 2))
        addField.typeText("Buy stamps\r")
        addField.typeText("Water plants\r")
        XCTAssertTrue(app.staticTexts["Buy stamps"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Water plants"].waitForExistence(timeout: 2))
        app.terminate()
    }

    /// Finishing a task flies a tile into the tray. The list stays: no full-screen reaction.
    func testFinishingATaskKeepsTheList() throws {
        let app = launch()
        let complete = app.buttons["Complete Book a haircut"]
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        complete.press(forDuration: 1)
        XCTAssertTrue(app.descendants(matching: .any)["Completed tasks, 4 completed today"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Do laundry"].exists, "the list stays on screen")
        XCTAssertTrue(app.buttons["addTaskButton"].exists, "Gazza never blocks the controls")
        app.terminate()
    }

    /// Return keeps an empty row for the next task. Holding a task's circle straight after
    /// must finish it the first time, even though that press also ends typing.
    func testFirstHoldFinishesATaskJustAdded() throws {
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
        complete.press(forDuration: 1)
        XCTAssertTrue(app.descendants(matching: .any)["Completed tasks, 1 completed today"].waitForExistence(timeout: 3),
                      "one hold should finish the task")
        app.terminate()
    }

    func testEditingUpNextDoesNotMoveTheList() throws {
        let app = launch()
        let upNext = app.staticTexts["Call Mom"]
        let below = app.staticTexts["Book a haircut"]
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
        let title = app.staticTexts["Do laundry"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        // Before the panel has been clicked (Finito not active)…
        title.hover()
        Thread.sleep(forTimeInterval: 3)
        // …and after clicking into it.
        app.buttons["addTaskButton"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).click()
        app.staticTexts["Book a haircut"].hover()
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
        let upNext = app.staticTexts["Call Mom"]
        XCTAssertTrue(upNext.waitForExistence(timeout: 5))
        app.buttons["addTaskButton"].coordinate(withNormalizedOffset: CGVector(dx: -3, dy: 0.5)).click() // make the panel key, so only the edit changes
        Thread.sleep(forTimeInterval: 2)
        upNext.click()
        XCTAssertTrue(app.textFields["Task"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 2)
        // Then a regular row.
        app.typeKey(.escape, modifierFlags: [])
        Thread.sleep(forTimeInterval: 2)
        app.staticTexts["Book a haircut"].click()
        XCTAssertTrue(app.textFields["Task"].waitForExistence(timeout: 2))
        Thread.sleep(forTimeInterval: 2)
        app.terminate()
    }
    func testDragReordersTasks() throws {
        try XCTSkipUnless(CGPreflightPostEventAccess(), "the test runner needs Accessibility access to move the pointer")
        let app = launch()
        let moving = app.staticTexts["Do laundry"]
        let target = app.staticTexts["Book a haircut"]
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

    func testTrashRemovesOnlyAfterAHold() throws {
        try XCTSkipUnless(CGPreflightPostEventAccess(), "the test runner needs Accessibility access to move the pointer")
        let app = launch()
        let task = app.staticTexts["Do laundry"]
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        task.hover()
        let trash = app.descendants(matching: .any)["Remove task"].firstMatch
        XCTAssertTrue(trash.waitForExistence(timeout: 2))
        let point = CGPoint(x: trash.frame.midX, y: trash.frame.midY)

        realHold(at: point, seconds: 1)
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertTrue(task.exists, "a short press must not remove the task")

        realHold(at: point, seconds: 3.4)
        XCTAssertTrue(task.waitForNonExistence(timeout: 2), "holding the trash should remove the task")
        app.terminate()
    }

    private func realHold(at point: CGPoint, seconds: TimeInterval) {
        func post(_ type: CGEventType) {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?
                .post(tap: .cghidEventTap)
        }
        post(.mouseMoved)
        Thread.sleep(forTimeInterval: 0.3)
        post(.leftMouseDown)
        Thread.sleep(forTimeInterval: seconds)
        post(.leftMouseUp)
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
