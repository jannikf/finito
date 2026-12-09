import XCTest

/// The README's and App Store's screenshots of the iPhone app: demo data only, in Gazza's usual
/// clothes whatever the date. Run on a 6.3" iPhone Pro simulator for the size App Store
/// Connect asks for (1206 × 2622).
@MainActor
final class ReleaseScreenshots: XCTestCase {
    private func launch(_ arguments: [String] = [], appearance: String = "light") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-gazzaCostume", "none", "-appearance", appearance] + arguments
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        // Let Gazza finish writing his words.
        Thread.sleep(forTimeInterval: 2.5)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testReleaseScreenshots() {
        let today = launch()
        XCTAssertTrue(today.buttons["addTaskButton"].waitForExistence(timeout: 10))
        shot(today, "01-today")

        // A task's Plan: a later day, a repeat, an estimate.
        let task = today.buttons["complete-Book a haircut"]
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        task.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 90, dy: 0)).tap()
        let plan = today.buttons["repeatButton"].firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 5))
        plan.tap()
        XCTAssertTrue(today.descendants(matching: .any)["planPicker"].waitForExistence(timeout: 5))
        shot(today, "02-plan")
        today.terminate()

        let focus = launch()
        let chip = focus.buttons["focusChip"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10))
        chip.tap()
        // A fresh simulator asks about notifications for the timer's end: say yes, as a
        // person starting a timer would, so the prompt isn't in the picture.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        shot(focus, "03-focus")
        focus.terminate()

        let completed = launch()
        XCTAssertTrue(completed.buttons["completedTasksButton"].waitForExistence(timeout: 10))
        completed.buttons["completedTasksButton"].tap()
        XCTAssertTrue(completed.descendants(matching: .any)["weekSummary"].waitForExistence(timeout: 5))
        shot(completed, "04-completed")
        completed.terminate()

        let dark = launch(["-FinitoCleared"], appearance: "dark")
        XCTAssertTrue(dark.buttons["addTaskButton"].waitForExistence(timeout: 10))
        shot(dark, "05-cleared-dark")
        dark.terminate()
    }
}
