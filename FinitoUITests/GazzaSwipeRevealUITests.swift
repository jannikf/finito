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

    func testEveryPoseRevealsDeleteAndCanCloseWithoutDeleting() {
        for (pose, arguments, title) in poses {
            let app = launch(arguments)
            let circle = app.buttons["complete-\(title)"]
            XCTAssertTrue(circle.waitForExistence(timeout: 5))
            capture(app, "\(pose)-closed")
            let y = circle.frame.midY
            swipe(app, y: y, from: app.frame.width - 45, dx: -90)
            let action = app.buttons["swipeDeleteButton"]
            XCTAssertTrue(action.waitForExistence(timeout: 3))
            XCTAssertTrue(app.buttons["Settings"].isHittable, "Swiping a task must not turn the page")
            capture(app, "\(pose)-trash-revealed")
            swipe(app, y: y, from: app.frame.width - 135, dx: 100)
            XCTAssertTrue(action.waitForNonExistence(timeout: 3))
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

    func testRegularTrashButtonDeletesAndUndoRestores() {
        let app = launch()
        let laundry = app.buttons["complete-Do laundry"]
        XCTAssertTrue(laundry.waitForExistence(timeout: 5))
        swipe(app, y: laundry.frame.midY, from: app.frame.width - 45, dx: -90)
        let action = app.buttons["swipeDeleteButton"]
        XCTAssertTrue(action.waitForExistence(timeout: 3))
        capture(app, "regular-trash-light")
        action.tap()
        XCTAssertTrue(laundry.waitForNonExistence(timeout: 3))
        app.buttons["undoButton"].tap()
        XCTAssertTrue(laundry.waitForExistence(timeout: 3))
        app.terminate()
    }

    func testTrashButtonAndUndoInDarkModeForBothRowStyles() {
        let app = launch(["-appearance", "dark"])
        for title in ["Call Mom", "Do laundry"] {
            let task = app.buttons["complete-\(title)"]
            XCTAssertTrue(task.waitForExistence(timeout: 5))
            swipe(app, y: task.frame.midY, from: app.frame.width - 45, dx: -90, velocity: 150)
            let action = app.buttons["swipeDeleteButton"]
            XCTAssertTrue(action.waitForExistence(timeout: 3))
            capture(app, title == "Call Mom" ? "up-next-trash-dark" : "regular-trash-dark")
            action.tap()
            XCTAssertTrue(task.waitForNonExistence(timeout: 3))
            let undo = app.buttons["undoButton"]
            XCTAssertTrue(undo.waitForExistence(timeout: 3))
            undo.tap()
            XCTAssertTrue(task.waitForExistence(timeout: 3))
        }
        app.terminate()
    }

    func testPaperTossAndUndoCanRepeatForBothRowStyles() {
        let app = launch(["-FinitoHoldUndo"])
        for title in ["Call Mom", "Do laundry"] {
            let task = app.buttons["complete-\(title)"]
            for _ in 0..<2 {
                XCTAssertTrue(task.waitForExistence(timeout: 5))
                swipe(app, y: task.frame.midY, from: app.frame.width - 45, dx: -90)
                let trash = app.buttons["swipeDeleteButton"]
                XCTAssertTrue(trash.waitForExistence(timeout: 3))
                trash.tap()
                let undo = app.buttons["undoButton"]
                XCTAssertTrue(undo.waitForExistence(timeout: 3))
                XCTAssertTrue(task.waitForNonExistence(timeout: 3))
                undo.tap()
                XCTAssertTrue(task.waitForExistence(timeout: 5))
                XCTAssertTrue(task.isHittable, "The unfolded task must accept the next interaction")
                XCTAssertFalse(trash.exists, "Undo must close the restored task's delete action")
            }
        }
        app.terminate()
    }

    func testOnlyOneTaskRevealsDeleteAtATime() {
        let app = launch()
        let first = app.buttons["complete-Call Mom"]
        let laundry = app.buttons["complete-Do laundry"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        // A tiny swipe still cancels rather than leaving an action open.
        swipe(app, y: first.frame.midY, from: app.frame.width - 45, dx: -22, velocity: 150)
        XCTAssertTrue(app.buttons["swipeDeleteButton"].waitForNonExistence(timeout: 3))
        swipe(app, y: first.frame.midY, from: app.frame.width - 45, dx: -90)
        XCTAssertTrue(app.buttons["swipeDeleteButton"].waitForExistence(timeout: 3))
        swipe(app, y: laundry.frame.midY, from: app.frame.width - 45, dx: -90)
        XCTAssertEqual(app.buttons.matching(identifier: "swipeDeleteButton").count, 1)
        app.buttons["swipeDeleteButton"].tap()
        XCTAssertTrue(laundry.waitForNonExistence(timeout: 3))
        XCTAssertTrue(first.exists, "Opening another task must close the first, not delete it")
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
        XCTAssertFalse(app.buttons["swipeDeleteButton"].exists)
        app.terminate()
    }
}
