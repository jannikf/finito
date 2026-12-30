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

    private func swipe(_ app: XCUIApplication, y: CGFloat, from x: CGFloat, dx: CGFloat, dy: CGFloat = 0) {
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
        start.press(forDuration: 0.01, thenDragTo: start.withOffset(CGVector(dx: dx, dy: dy)),
                    withVelocity: XCUIGestureVelocity(rawValue: 700), thenHoldForDuration: 0)
    }

    func testEveryPoseRevealsAndSlidesBackWithoutDeleting() {
        for (pose, arguments, title) in poses {
            let app = launch(arguments)
            let circle = app.buttons["complete-\(title)"]
            XCTAssertTrue(circle.waitForExistence(timeout: 5))
            capture(app, "\(pose)-closed")
            // Short of the delete point: the card slides back and nothing is deleted.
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

    func testDeletedTaskWaitsInTheTrashAndRestoresToToday() {
        let app = launch(["-FinitoEmptyTrash"])
        let laundry = app.buttons["complete-Do laundry"]
        XCTAssertTrue(laundry.waitForExistence(timeout: 5))
        swipe(app, y: laundry.frame.midY, from: app.frame.width - 45, dx: -260)
        XCTAssertTrue(laundry.waitForNonExistence(timeout: 3))
        app.buttons["trashButton"].tap()
        let restore = app.buttons["restore-Do laundry"]
        XCTAssertTrue(restore.waitForExistence(timeout: 3))
        restore.tap()
        XCTAssertTrue(app.staticTexts["trashEmpty"].waitForExistence(timeout: 3))
        // The Trash is a sheet: it stays open to restore more, and swipes down to close (#65).
        app.descendants(matching: .any)["trashHeader"].firstMatch.swipeDown(velocity: .fast)
        XCTAssertTrue(restore.waitForNonExistence(timeout: 3))
        XCTAssertTrue(laundry.waitForExistence(timeout: 3), "The restored task is back on today's list")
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

    func testEveryPromotedTaskCompletesOnOneTapAfterBringingBack() {
        let app = launch()
        let first = app.buttons["complete-Call Mom"]
        first.tap()
        let done = app.buttons["done-Call Mom"]
        XCTAssertTrue(done.waitForExistence(timeout: 3))
        done.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        for title in ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday", "Return library books"] {
            let button = app.buttons["complete-\(title)"]
            XCTAssertTrue(button.waitForExistence(timeout: 3))
            button.tap()
            XCTAssertTrue(button.waitForNonExistence(timeout: 3), "One tap must finish \(title)")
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
