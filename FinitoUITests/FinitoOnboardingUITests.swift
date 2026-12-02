import XCTest

@MainActor
final class FinitoOnboardingUITests: XCTestCase {
    func testWelcomeCanBeSkippedAndReplayedFromSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-FinitoDemo", "-FinitoEmpty", "-FinitoOnboarding"]
        app.launch()

        let skip = app.buttons["Skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Plan."].exists)
        XCTAssertEqual(app.descendants(matching: .any)["onboardingPage"].label, "Page 1 of 3")
        XCTAssertFalse(app.buttons["Back"].exists, "the first page has no Back")
        skip.tap()

        XCTAssertTrue(app.buttons["addTaskButton"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()
        let replay = app.buttons["Show welcome guide"]
        XCTAssertTrue(replay.waitForExistence(timeout: 5))
        replay.tap()

        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(app.staticTexts["Do."].waitForExistence(timeout: 2))
        XCTAssertEqual(app.descendants(matching: .any)["onboardingPage"].label, "Page 2 of 3")
        app.buttons["Back"].tap()
        XCTAssertTrue(app.staticTexts["Plan."].waitForExistence(timeout: 2))
        next.tap()
        next.tap()
        XCTAssertTrue(app.staticTexts["Finito!"].waitForExistence(timeout: 2))
        XCTAssertFalse(next.exists)
        app.buttons["Get started"].tap()
        XCTAssertTrue(replay.waitForExistence(timeout: 5))
    }
}
