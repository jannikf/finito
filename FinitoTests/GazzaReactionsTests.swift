import XCTest
@testable import Finito

@MainActor
final class GazzaReactionsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000)

    func testWorkloadPosesCoverEmptyFinaleAndCrowdedStates() {
        XCTAssertEqual(GazzaReaction.resting(open: 0, completed: 0).pose, .sceptical)
        XCTAssertEqual(GazzaReaction.resting(open: 0, completed: 3).pose, .satisfied)
        XCTAssertEqual(GazzaReaction.resting(open: 1, completed: 3).pose, .excited)
        XCTAssertEqual(GazzaReaction.resting(open: 9, completed: 0).pose, .confident)
        XCTAssertEqual(GazzaReaction.resting(open: 10, completed: 0).pose, .overwhelmed)
        XCTAssertEqual(GazzaReaction.resting(open: 25, completed: 0).pose, .overwhelmed)
    }

    func testFinaleAndClearingTakePriorityOverOrdinaryCooldown() {
        let director = GazzaDirector()
        director.respond(to: .completed, open: 3, now: start)
        director.respond(to: .completed, open: 1, now: start.addingTimeInterval(0.5))
        XCTAssertEqual(director.reaction?.pose, .excited)
        director.respond(to: .completed, open: 0, now: start.addingTimeInterval(1))
        XCTAssertEqual(director.reaction?.pose, .dramatic)
        XCTAssertTrue(GazzaDirector.Event.cleared.lines.contains(director.reaction!.line))
    }

    func testRapidEntryDoesNotChatterButCrossingTenStillReacts() {
        let director = GazzaDirector()
        director.respond(to: .added, open: 8, now: start)
        let initial = director.reaction
        director.respond(to: .added, open: 9, now: start.addingTimeInterval(0.2))
        XCTAssertEqual(director.reaction, initial)
        director.respond(to: .added, open: 10, now: start.addingTimeInterval(0.4))
        XCTAssertEqual(director.reaction?.pose, .overwhelmed)
    }

    func testUndoIsImmediateAndSettlingDoesNotReplayIt() {
        let director = GazzaDirector()
        director.respond(to: .completed, open: 0, now: start)
        director.respond(to: .undone, open: 1, now: start.addingTimeInterval(0.1))
        XCTAssertEqual(director.reaction?.pose, .sceptical)
        let revision = director.revision
        director.settle()
        XCTAssertNil(director.reaction)
        XCTAssertEqual(director.revision, revision)
    }

    func testARepertoireRotatesWithoutImmediateRepeats() {
        let director = GazzaDirector()
        var previous: String?
        var seen = Set<String>()
        for index in 0..<20 {
            director.respond(to: .reordered, open: 5, now: start.addingTimeInterval(Double(index) * 4))
            let line = director.reaction!.line
            XCTAssertNotEqual(line, previous)
            seen.insert(line)
            previous = line
        }
        XCTAssertEqual(seen.count, GazzaDirector.Event.reordered.lines.count)
    }
}
