import XCTest

/// A task's menu on Today: which task it's for (#63), holding another task while it's open
/// (#61), and postponing from it (#66).
@MainActor
final class TaskMenuUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoHoldUndo"]
        app.launch()
        XCTAssertTrue(check("Call Mom").waitForExistence(timeout: 5))
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    private func check(_ title: String) -> XCUIElement { app.buttons["complete-\(title)"] }

    /// On the title, not the circle (holding the circle finishes the task).
    private func title(_ title: String) -> XCUICoordinate {
        check(title).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 120, dy: 0))
    }

    private var menu: XCUIElement { app.buttons["heldMenu.trash"] }

    private func wait(_ element: XCUIElement, gone: Bool = false, timeout: TimeInterval = 3) -> Bool {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == %@", NSNumber(value: !gone)), object: element)
        return XCTWaiter.wait(for: [done], timeout: timeout) == .completed
    }

    private func isMarked(_ title: String) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND selected == true", title)).count > 0
    }

    /// The menu's task is marked while the menu is open, and only then.
    func testTheTaskIsMarkedWhileItsMenuIsOpen() {
        XCTAssertFalse(isMarked("Do laundry"))
        title("Do laundry").press(forDuration: 0.8)
        XCTAssertTrue(wait(menu))
        XCTAssertTrue(isMarked("Do laundry"))
        XCTAssertFalse(isMarked("Book a haircut"))
        shot("menu-marked")

        // A tap elsewhere closes it, and only closes it: no rename starts underneath.
        title("Book a haircut").tap()
        XCTAssertTrue(wait(menu, gone: true))
        XCTAssertFalse(isMarked("Do laundry"))
        XCTAssertFalse(app.textFields.firstMatch.exists || app.textViews.firstMatch.exists)
    }

    /// Holding another task while a menu is open moves the menu to it in the one press.
    func testHoldingAnotherTaskMovesTheMenu() {
        title("Do laundry").press(forDuration: 0.8)
        XCTAssertTrue(wait(menu))
        // Above the open menu, which hangs under Do laundry.
        title("Book a haircut").press(forDuration: 0.8)
        XCTAssertTrue(wait(menu))
        XCTAssertTrue(isMarked("Book a haircut"))
        XCTAssertFalse(isMarked("Do laundry"))
        shot("menu-moved")
        // It's that task's menu: Make Up Next moves it.
        app.buttons["heldMenu.arrow.up.to.line"].tap()
        let moved = NSPredicate(format: "value == %@", "Up next")
        expectation(for: moved, evaluatedWith: check("Book a haircut"))
        waitForExpectations(timeout: 3)
    }

    /// Holding another task while a menu is open, then dragging it, reorders it.
    func testHoldAndDragAnotherTaskThroughAnOpenMenu() {
        title("Do laundry").press(forDuration: 0.8)
        XCTAssertTrue(wait(menu))
        // Above the open menu, which hangs under Do laundry.
        title("Book a haircut").press(forDuration: 0.8, thenDragTo: title("Call Mom"),
                                            withVelocity: 250, thenHoldForDuration: 0.6)
        let moved = NSPredicate(format: "value == %@", "Up next")
        expectation(for: moved, evaluatedWith: check("Book a haircut"))
        waitForExpectations(timeout: 3)
        XCTAssertFalse(menu.exists)
    }

    /// Postpone → Tomorrow takes the task off Today; Undo puts it back where it was.
    func testPostponeToTomorrowAndUndo() {
        title("Do laundry").press(forDuration: 0.8)
        XCTAssertTrue(wait(menu))
        app.buttons["heldMenu.clock.arrow.circlepath"].tap()
        XCTAssertTrue(wait(app.buttons["heldMenu.sunrise"]))
        XCTAssertTrue(app.buttons["heldMenu.calendar.badge.clock"].exists)
        XCTAssertFalse(menu.exists, "The days take the menu's place")
        shot("postpone-choices")

        // Back, and in again.
        app.buttons["heldMenu.chevron.left"].tap()
        XCTAssertTrue(wait(menu))
        app.buttons["heldMenu.clock.arrow.circlepath"].tap()
        XCTAssertTrue(wait(app.buttons["heldMenu.sunrise"]))

        app.buttons["heldMenu.sunrise"].tap()
        XCTAssertTrue(wait(check("Do laundry"), gone: true))
        XCTAssertTrue(app.staticTexts["Postponed to tomorrow"].waitForExistence(timeout: 2))
        shot("postponed")

        app.buttons["undoButton"].tap()
        XCTAssertTrue(wait(check("Do laundry")))
        let haircut = check("Book a haircut").frame.minY
        let laundry = check("Do laundry").frame.minY
        let anna = check("Reply to Anna about Saturday").frame.minY
        XCTAssertTrue(haircut < laundry && laundry < anna, "Back in its place")
    }

    /// Later's ⋯ opens Plan: the calendar opens, Someday moves the task there, and Today brings it
    /// back to the list (#76).
    func testLaterPlansADayAndBringsBackToToday() {
        title("Do laundry").press(forDuration: 0.8)
        XCTAssertTrue(wait(menu))
        app.buttons["heldMenu.clock.arrow.circlepath"].tap()
        XCTAssertTrue(wait(app.buttons["heldMenu.sunrise"]))
        app.buttons["heldMenu.sunrise"].tap()
        XCTAssertTrue(wait(check("Do laundry"), gone: true))

        app.buttons["laterLink"].tap()
        let more = app.buttons["More for Do laundry"]
        XCTAssertTrue(wait(more))
        shot("later")
        more.tap()
        let delete = app.buttons["laterDelete"]
        XCTAssertTrue(wait(delete))
        XCTAssertTrue(app.buttons["Tomorrow"].isSelected, "It opens on the day it has")
        sleep(1)
        shot("later-plan")
        app.buttons["On a day"].tap()
        XCTAssertTrue(wait(app.buttons["Next month"]))
        sleep(1)
        shot("later-plan-calendar")
        XCTAssertTrue(app.buttons["On a day"].isSelected)
        XCTAssertFalse(app.buttons["Tomorrow"].isSelected, "One choice at a time")
        XCTAssertTrue(delete.isHittable, "The sheet grows with the calendar")
        app.buttons["Someday"].tap()
        XCTAssertTrue(wait(delete, gone: true), "Choosing closes the panel")

        more.tap()
        XCTAssertTrue(wait(delete))
        XCTAssertTrue(app.buttons["Someday"].isSelected)
        app.descendants(matching: .any)["planPicker"].buttons["Today"].firstMatch.tap()
        XCTAssertTrue(wait(delete, gone: true))
        if app.buttons["laterDone"].exists { app.buttons["laterDone"].tap() }
        XCTAssertTrue(wait(check("Do laundry")), "It's on today's list")
    }
}
