import XCTest
@testable import Finito

@MainActor
final class StepsTests: XCTestCase {
    func testTidyingTheModelsSteps() {
        let steps = StepsModel.tidy(["1. research destinations", "- Book flights.", "Step 3: pack",
                                     "", "Book flights", "Plan the holiday", String(repeating: "x", count: 90),
                                     "a", "b", "c", "d", "e"], title: "Plan the holiday")
        XCTAssertEqual(steps, ["Research destinations", "Book flights", "Pack", "A", "B", "C"])
    }

    func testATaskBecomesItsStepsInItsPlace() {
        let s = FinitoStore(persistence: nil)
        let a = s.add("A")!
        let big = s.add("Plan the holiday")!
        let c = s.add("C")!
        let trash = s.breakUp(big.id, into: ["Pick a place", " ", "Book flights"])
        XCTAssertNotNil(trash)
        XCTAssertEqual(s.tasks.map(\.title), ["A", "Pick a place", "Book flights", "C"])
        XCTAssertNil(s.task(big.id))
        XCTAssertEqual(s.trashedItem(trash!)?.title, "Plan the holiday")
        XCTAssertNotNil(s.task(a.id)); XCTAssertNotNil(s.task(c.id))
    }

    func testUpNextBreaksIntoStepsThatLeadTheList() {
        let s = FinitoStore(persistence: nil)
        let big = s.add("Clean the garage")!
        _ = s.add("B")
        s.breakUp(big.id, into: ["Sort", "Sweep"])
        XCTAssertEqual(s.tasks.map(\.title), ["Sort", "Sweep", "B"])
    }

    func testNothingHappensWithoutSteps() {
        let s = FinitoStore(persistence: nil)
        let big = s.add("Big")!
        XCTAssertNil(s.breakUp(big.id, into: ["  "]))
        XCTAssertEqual(s.tasks.map(\.title), ["Big"])
    }
}
