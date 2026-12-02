import XCTest
@testable import Finito

final class FinitoCompletionTests: XCTestCase {
    func testListCelebrationWaitsForAllFlightsEvenWhenTheyLandOutOfOrder() {
        let earlier = item()
        let final = item()
        let today = [earlier, final]
        var celebration = FinitoCompletion()

        celebration.filed(earlier.id, cleared: false)
        celebration.filed(final.id, cleared: true)
        celebration.landed(flightsFinished: false, today: today, hasOpenTasks: false)
        XCTAssertNil(celebration.clearID)

        celebration.landed(flightsFinished: true, today: today, hasOpenTasks: false)
        XCTAssertEqual(celebration.clearID, final.id)
    }

    func testUndoOrANewTaskCancelsTheCelebration() {
        let final = item()
        var celebration = FinitoCompletion()

        celebration.filed(final.id, cleared: true)
        celebration.reopened()
        celebration.landed(flightsFinished: true, today: [final], hasOpenTasks: false)
        XCTAssertNil(celebration.clearID)

        celebration.filed(final.id, cleared: true)
        celebration.landed(flightsFinished: true, today: [final], hasOpenTasks: false)
        XCTAssertEqual(celebration.clearID, final.id)
        celebration.reopened()
        XCTAssertNil(celebration.clearID)
    }

    func testNoCelebrationWhenTasksCameBackBeforeLanding() {
        let final = item()
        var celebration = FinitoCompletion()

        celebration.filed(final.id, cleared: true)
        celebration.landed(flightsFinished: true, today: [final], hasOpenTasks: true)
        XCTAssertNil(celebration.clearID)
    }

    private func item() -> FiledItem {
        let now = Date()
        return FiledItem(id: UUID(), title: "Test", createdAt: now, filedAt: now)
    }
}
