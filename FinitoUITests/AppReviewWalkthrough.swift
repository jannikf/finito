import XCTest

/// The App Review screen recording, played on a physical iPhone while it's being recorded:
/// from the Home Screen through the welcome guide and every feature, at a pace a reviewer can
/// follow. Launched in demo mode with no tasks, Finito starts with an empty list that's never saved or
/// synced, so the phone's own tasks are left alone.
///
/// Skipped in normal test runs. To play it, start Screen Recording on the phone, then:
///
///     TEST_RUNNER_FINITO_WALKTHROUGH=1 xcodebuild test -project Finito.xcodeproj -scheme Finito \
///       -destination 'platform=iOS,id=<device UDID>' -allowProvisioningUpdates \
///       -only-testing:FinitoUITests/AppReviewWalkthrough
@MainActor
final class AppReviewWalkthrough: XCTestCase {
    private var app: XCUIApplication!

    /// A beat for the viewer to take in what just happened.
    private func pause(_ seconds: Double = 1.4) { Thread.sleep(forTimeInterval: seconds) }

    private func swipe(y: CGFloat, from x: CGFloat, dx: CGFloat) {
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
        start.press(forDuration: 0.01, thenDragTo: start.withOffset(CGVector(dx: dx, dy: 0)),
                    withVelocity: XCUIGestureVelocity(rawValue: 500), thenHoldForDuration: 0)
    }

    func testAppReviewWalkthrough() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FINITO_WALKTHROUGH"] == "1",
                          "Only for recording the App Review video")
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoEmpty", "-FinitoOnboarding", "-FinitoHoldUndo"]

        // 1. The Home Screen, then Finito opens on its welcome guide.
        XCUIDevice.shared.press(.home)
        pause(2.5)
        app.launch()
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        pause(2.5)
        next.tap()
        pause(2.5)
        next.tap()
        pause(2.5)
        app.buttons["Get started"].tap()
        pause(2)

        // 2. Adding tasks: Return after each keeps the row for the next one.
        app.buttons["addTaskButton"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        pause(0.8)
        let field = app.textFields["addTaskField"]
        for title in ["Call the dentist", "Buy milk", "Water the plants", "Book train tickets"] {
            field.typeText(title + "\n")
            pause(0.7)
        }
        pause(0.6)
        app.buttons["doneTypingButton"].tap()
        pause(2)

        // 3. Editing: tap a task's text and change it.
        app.buttons["complete-Buy milk"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .withOffset(CGVector(dx: 90, dy: 0)).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        pause(1)
        app.typeText(" and bread")
        pause(1)
        app.buttons["doneTypingButton"].tap()
        XCTAssertTrue(app.buttons["complete-Buy milk and bread"].waitForExistence(timeout: 5))
        pause(2)

        // 4. Reordering: hold a task and carry it onto the Up Next card.
        let tickets = app.buttons["complete-Book train tickets"]
        let card = app.buttons["complete-Call the dentist"]
        let start = tickets.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 120, dy: 0))
        let target = card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 120, dy: 0))
        start.press(forDuration: 0.9, thenDragTo: target, withVelocity: 200, thenHoldForDuration: 0.6)
        pause(2.5)

        // 5. Finishing: hold a task's circle. Then one more, and Undo brings it back.
        app.buttons["complete-Book train tickets"].press(forDuration: 1)
        pause(2.5)
        app.buttons["complete-Water the plants"].press(forDuration: 1)
        let undo = app.buttons["undoButton"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3))
        pause(1)
        undo.tap()
        XCTAssertTrue(app.buttons["complete-Water the plants"].waitForExistence(timeout: 3))
        pause(2.5)

        // 6. Removing: swipe a task away into the bin, then restore it from the Trash.
        let milk = app.buttons["complete-Buy milk and bread"]
        swipe(y: milk.frame.midY, from: app.frame.width - 45, dx: -260)
        XCTAssertTrue(milk.waitForNonExistence(timeout: 3))
        pause(2)
        app.buttons["trashButton"].tap()
        let restore = app.buttons["restore-Buy milk and bread"]
        XCTAssertTrue(restore.waitForExistence(timeout: 5))
        pause(2)
        restore.tap()
        pause(2)
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(milk.waitForExistence(timeout: 5))
        pause(2.5)

        // 7. Completed, from the sunset icon: today's finished task and what's still open.
        app.buttons["completedTasksButton"].tap()
        XCTAssertTrue(app.buttons["Today"].waitForExistence(timeout: 5))
        pause(3)
        app.buttons["Today"].tap()
        pause(2)

        // 8. Settings: sound, haptics, appearance and the app icon, each put back as it was.
        app.buttons["Settings"].tap()
        let sound = app.descendants(matching: .any)["soundToggle"]
        XCTAssertTrue(sound.waitForExistence(timeout: 5))
        pause(1.5)
        sound.tap(); pause(0.8); sound.tap(); pause(1)
        let haptics = app.descendants(matching: .any)["hapticsToggle"]
        haptics.tap(); pause(0.8); haptics.tap(); pause(1)

        let appearances = ["appearance-system", "appearance-light", "appearance-dark"]
        let chosen = appearances.first { app.buttons[$0].isSelected } ?? "appearance-system"
        let other = chosen == "appearance-dark" ? "appearance-light" : "appearance-dark"
        app.buttons[other].tap()
        pause(2)
        app.buttons[chosen].tap()
        pause(1.5)

        let iconRow = app.buttons["appIconRow"]
        let currentIcon = (iconRow.value as? String) ?? "Pomodoro"
        let otherIcon = currentIcon == "Pomodoro" ? "Mozzarella" : "Pomodoro"
        iconRow.tap()
        XCTAssertTrue(app.buttons[otherIcon].waitForExistence(timeout: 5))
        pause(1.5)
        app.buttons[otherIcon].tap()
        dismissIconAlert()
        pause(1.5)
        app.buttons[currentIcon].tap()
        dismissIconAlert()
        pause(1.5)
        app.buttons["closeIconPicker"].tap()
        pause(1.5)

        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 5))
        pause(3)
    }

    /// iOS confirms an icon change with its own alert, outside the app.
    private func dismissIconAlert() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let ok = springboard.buttons["OK"]
        if ok.waitForExistence(timeout: 2) {
            pause(1)
            ok.tap()
        }
    }
}
