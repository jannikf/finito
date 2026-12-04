import XCTest

@MainActor
final class GazzaSwipeRevealUITests: XCTestCase {
    private let poses: [(String, [String], String)] = [
        ("folded", [], "Call Mom"),
        ("encore-dark", ["-FinitoFinale", "-appearance", "dark"], "Return library books"),
        ("overwhelmed", ["-FinitoCrowded"], "Call Mom")
    ]

    private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-appearance", "light"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 10))
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func swipe(_ app: XCUIApplication, y: CGFloat, from x: CGFloat, dx: CGFloat, dy: CGFloat = 0,
                       velocity: CGFloat = 700) {
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
        let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x + dx, dy: y + dy))
        start.press(forDuration: 0.01, thenDragTo: end,
                    withVelocity: XCUIGestureVelocity(rawValue: velocity), thenHoldForDuration: 0)
    }

    func testEveryPoseRevealsAndSlidesBackWithoutDeleting() {
        for (pose, arguments, title) in poses {
            let app = launch(arguments)
            let circle = app.buttons["complete-\(title)"]
            XCTAssertTrue(circle.waitForExistence(timeout: 5))
            capture(app, "\(pose)-closed")
            // Short of the tomato bursting: the card slides back and nothing is deleted.
            swipe(app, y: circle.frame.midY, from: app.frame.width - 45, dx: -130)
            XCTAssertTrue(app.buttons["Settings"].isHittable, "Swiping the card must not turn the page")
            sleep(1)
            XCTAssertTrue(circle.exists)
            XCTAssertTrue(circle.isHittable)
            capture(app, "\(pose)-restored")
            app.terminate()
        }
    }

    func testSwipingFarDeletesOnlyThatTask() {
        let app = launch()
        let first = app.buttons["complete-Call Mom"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        swipe(app, y: first.frame.midY, from: app.frame.width - 45, dx: -260)
        XCTAssertTrue(first.waitForNonExistence(timeout: 3))
        let next = app.buttons["complete-Book a haircut"]
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        XCTAssertEqual(next.value as? String, "Up next")
        XCTAssertTrue(app.buttons["undoButton"].waitForExistence(timeout: 3))
        app.terminate()
    }

    func testOtherTasksSwipeTheSameWay() {
        let app = launch()
        let laundry = app.buttons["complete-Do laundry"]
        XCTAssertTrue(laundry.waitForExistence(timeout: 5))
        swipe(app, y: laundry.frame.midY, from: app.frame.width - 45, dx: -130)
        sleep(1)
        XCTAssertTrue(laundry.isHittable, "A short swipe slides the task back")
        swipe(app, y: laundry.frame.midY, from: app.frame.width - 45, dx: -260)
        XCTAssertTrue(laundry.waitForNonExistence(timeout: 3))
        app.buttons["undoButton"].tap()
        XCTAssertTrue(laundry.waitForExistence(timeout: 3))
        app.terminate()
    }

    /// Slow drags exercise continuous deformation and cancellation, including the smaller
    /// regular-row tomato in dark mode. The same task must still delete and undo afterward.
    func testTomatoSquashAndUndoInDarkMode() {
        let app = launch(["-appearance", "dark"])
        let first = app.buttons["complete-Call Mom"]
        let laundry = app.buttons["complete-Do laundry"]
        for task in [first, laundry] {
            XCTAssertTrue(task.waitForExistence(timeout: 5))
            swipe(app, y: task.frame.midY, from: app.frame.width - 45, dx: -145, velocity: 100)
            XCTAssertTrue(task.isHittable, "Releasing before the threshold must restore the task")
        }
        swipe(app, y: laundry.frame.midY, from: app.frame.width - 45, dx: -260, velocity: 220)
        XCTAssertTrue(laundry.waitForNonExistence(timeout: 3))
        let undo = app.buttons["undoButton"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        undo.tap()
        XCTAssertTrue(laundry.waitForExistence(timeout: 3))
        swipe(app, y: first.frame.midY, from: app.frame.width - 45, dx: -260, velocity: 220)
        XCTAssertTrue(first.waitForNonExistence(timeout: 3))
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        undo.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        app.terminate()
    }

    func testFullSwipeRemovesForEveryPose() {
        for (pose, arguments, title) in poses {
            let app = launch(arguments)
            let circle = app.buttons["complete-\(title)"]
            XCTAssertTrue(circle.waitForExistence(timeout: 5))
            swipe(app, y: circle.frame.midY, from: app.frame.width - 40, dx: -app.frame.width + 65)
            XCTAssertTrue(circle.waitForNonExistence(timeout: 4), pose)
            if pose == "encore-dark" {
                XCTAssertTrue(app.staticTexts["workbenchStatus"].waitForExistence(timeout: 3))
            } else {
                XCTAssertTrue(app.buttons["complete-Book a haircut"].waitForExistence(timeout: 3))
            }
            app.terminate()
        }
    }

    func testEveryPromotedTaskCompletesOnOneHoldAfterUndo() {
        let app = launch(["-FinitoHoldUndo"])
        let first = app.buttons["complete-Call Mom"]
        first.press(forDuration: 0.95)
        let undo = app.buttons["undoButton"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        undo.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        for title in ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday", "Return library books"] {
            let button = app.buttons["complete-\(title)"]
            XCTAssertTrue(button.waitForExistence(timeout: 3))
            button.press(forDuration: 0.95)
            XCTAssertTrue(button.waitForNonExistence(timeout: 3), "One hold must finish \(title)")
        }
        XCTAssertTrue(app.staticTexts["workbenchStatus"].waitForExistence(timeout: 3))
        app.terminate()
    }

    func testVerticalScrollingCanStartOnUpNext() {
        let app = launch(["-FinitoCrowded"])
        let circle = app.buttons["complete-Call Mom"]
        XCTAssertTrue(circle.waitForExistence(timeout: 5))
        let initialY = circle.frame.midY
        swipe(app, y: initialY, from: app.frame.width / 2, dx: 0, dy: -170)
        XCTAssertLessThan(circle.frame.midY, initialY - 50)
        XCTAssertTrue(circle.exists, "Scrolling must not delete the card")
        app.terminate()
    }
}
