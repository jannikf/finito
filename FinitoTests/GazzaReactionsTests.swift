import XCTest
@testable import Finito

@MainActor
final class GazzaReactionsTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000)

    func testATapGivesAnotherLine() {
        let director = GazzaDirector()
        let first = director.resting(open: 3, completed: 1)
        XCTAssertEqual(director.resting(open: 3, completed: 1).line, first.line, "The line holds while nothing changes")
        director.anotherLine()
        let second = director.resting(open: 3, completed: 1)
        XCTAssertNotEqual(second.line, first.line)
        XCTAssertEqual(second.pose, first.pose)
    }

    func testATapEndsALiveReaction() {
        let director = GazzaDirector()
        director.respond(to: .firstTask, open: 1)
        XCTAssertNotNil(director.reaction)
        director.anotherLine()
        XCTAssertNil(director.reaction)
    }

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
            director.respond(to: .reordered, open: 5, now: start.addingTimeInterval(Double(index) * GazzaDirector.sceneRest))
            let line = director.reaction!.line
            XCTAssertNotEqual(line, previous)
            seen.insert(line)
            previous = line
        }
        XCTAssertEqual(seen.count, min(20, GazzaDirector.Event.reordered.lines.count))
    }

    func testANewTaskAfterTheCurtainIsAnEncoreNotApplause() {
        let director = GazzaDirector()
        director.respond(to: .completed, open: 0, done: 3, now: start)
        XCTAssertTrue(GazzaDirector.Event.cleared.lines.contains(director.reaction!.line))
        // Straight after the applause, and still heard: it's a big moment.
        director.respond(to: .added, open: 1, done: 3, now: start.addingTimeInterval(1))
        XCTAssertTrue(GazzaDirector.Event.encore.lines.contains(director.reaction!.line))
        director.settle()
        let resting = director.resting(open: 1, completed: 3, now: start)
        XCTAssertEqual(resting.pose, .excited)
        XCTAssertFalse(GazzaReaction.resting(open: 0, completed: 3).line.isEmpty)
        XCTAssertNotEqual(resting.line, "Magnifico. I'll take the credit.")
        XCTAssertTrue(GazzaLines.soloEncore.contains(resting.line))
    }

    func testScenesFollowTheWholeSituation() {
        let director = GazzaDirector()
        var noon = DateComponents(calendar: .current, year: 2026, month: 12, day: 3, hour: 12).date!
        XCTAssertEqual(director.scene(for: .added, open: 1, done: 0, now: noon), .firstTask)
        XCTAssertEqual(director.scene(for: .added, open: 1, done: 2, now: noon), .encore)
        XCTAssertEqual(director.scene(for: .added, open: 7, done: 0, now: noon), .piling)
        XCTAssertEqual(director.scene(for: .added, open: 12, done: 0, now: noon), .crowded)
        XCTAssertEqual(director.scene(for: .completed, open: 0, done: 9, now: noon), .grandFinale)
        XCTAssertEqual(director.scene(for: .completed, open: 3, done: 1, now: noon), .firstWin)
        XCTAssertEqual(director.scene(for: .removed, open: 0, done: 0, now: noon), .cancelledShow)
        noon = DateComponents(calendar: .current, year: 2026, month: 12, day: 3, hour: 23, minute: 30).date!
        XCTAssertEqual(director.scene(for: .added, open: 3, done: 0, now: noon), .lateShift)
    }

    func testRestingLineHoldsStillForTheSameSituation() {
        let a = GazzaReaction.resting(open: 3, completed: 2, now: start)
        let b = GazzaReaction.resting(open: 3, completed: 2, now: start.addingTimeInterval(60))
        XCTAssertEqual(a, b)
        // The director picks at random, but keeps its pick while the situation holds.
        let director = GazzaDirector()
        let first = director.resting(open: 3, completed: 2, now: start)
        for _ in 0..<10 { XCTAssertEqual(director.resting(open: 3, completed: 2, now: start), first) }
    }

    func testRestingLinesAreRandomAcrossSituations() {
        var seen = Set<String>()
        for _ in 0..<60 {
            let director = GazzaDirector()
            seen.insert(director.resting(open: 0, completed: 0, drafting: true, now: start).line)
            seen.insert(director.resting(open: 0, completed: 4, drafting: true, now: start).line)
        }
        XCTAssertGreaterThan(seen.intersection(GazzaReaction.moreAfterTheBow).count, 2)
    }

    /// The bug: finish everything, tap + and Gazza still applauded while the new task was typed.
    func testReachingForMoreAfterTheBowIsNotApplause() {
        let director = GazzaDirector()
        director.respond(to: .completed, open: 0, done: 3, now: start)
        director.respond(to: .drafting, open: 0, done: 3, now: start.addingTimeInterval(1))
        let more = director.reaction!
        XCTAssertTrue(GazzaReaction.moreAfterTheBow.contains(more.line))
        XCTAssertFalse(more.line.contains("Magnifico"))
        director.settle()
        let typing = director.resting(open: 0, completed: 3, drafting: true, now: start)
        XCTAssertTrue(GazzaReaction.moreAfterTheBow.contains(typing.line))
        // Not typing, nothing open: the applause is earned.
        XCTAssertEqual(director.resting(open: 0, completed: 3, now: start).pose, .satisfied)
    }

    func testOpeningARowIsQuietUnlessTheShowWasOver() {
        let director = GazzaDirector()
        director.respond(to: .drafting, open: 0, done: 0, now: start)
        XCTAssertNil(director.reaction)
        director.respond(to: .drafting, open: 2, done: 1, now: start)
        XCTAssertNil(director.reaction)
        XCTAssertEqual(director.resting(open: 0, completed: 0, drafting: true, now: start).pose, .sceptical)
    }

    func testEncoresKeepGrowingAfterTheCurtain() {
        let director = GazzaDirector()
        director.respond(to: .completed, open: 0, done: 2, now: start)
        director.respond(to: .added, open: 1, done: 2, now: start.addingTimeInterval(1))
        XCTAssertTrue(GazzaDirector.Event.encore.lines.contains(director.reaction!.line))
        XCTAssertEqual(director.scene(for: .added, open: 2, done: 2, now: start), .encoreGrows)
        director.respond(to: .added, open: 2, done: 2, now: start.addingTimeInterval(61))
        XCTAssertTrue(GazzaDirector.Event.encoreGrows.lines.contains(director.reaction!.line))
        let resting = director.resting(open: 2, completed: 2, now: start)
        XCTAssertNotEqual(resting.line, "One at a time, darling.")
        // Ticking one off ends the encore mood: back to the ordinary show.
        director.respond(to: .completed, open: 1, done: 3, now: start.addingTimeInterval(20))
        XCTAssertFalse(director.afterCurtain)
    }

    func testCuttingTheLastTaskAlsoDropsTheCurtain() {
        let director = GazzaDirector()
        director.respond(to: .removed, open: 0, done: 2, now: start)
        XCTAssertEqual(director.reaction?.pose, .satisfied)
        XCTAssertTrue(GazzaDirector.Event.cutToCurtain.lines.contains(director.reaction!.line))
        XCTAssertTrue(director.afterCurtain)
        XCTAssertEqual(director.scene(for: .drafting, open: 0, done: 2, now: start), .moreAfterTheBow)
    }

    /// After a relaunch the director never saw the curtain fall, but the counts tell it.
    func testAnEncoreIsRecognisedEvenAfterALaunch() {
        let director = GazzaDirector()
        director.respond(to: .added, open: 1, done: 5, now: start)
        XCTAssertTrue(director.afterCurtain)
        director.settle()
        XCTAssertTrue(GazzaLines.soloEncore.contains(director.resting(open: 1, completed: 5, now: start).line))
    }

    func testOrdinaryMomentsAreMostlyMetWithSilence() {
        let director = GazzaDirector()
        director.respond(to: .reordered, open: 4, now: start)
        let first = director.reaction
        XCTAssertNotNil(first)
        // Within the minute: nothing new, whatever happens.
        director.respond(to: .edited, open: 4, now: start.addingTimeInterval(30))
        director.respond(to: .added, open: 5, now: start.addingTimeInterval(45))
        XCTAssertEqual(director.reaction, first)
        // After the minute, a different kind of moment may speak…
        director.respond(to: .edited, open: 5, now: start.addingTimeInterval(70))
        XCTAssertTrue(GazzaDirector.Event.edited.lines.contains(director.reaction!.line))
        let edited = director.reaction
        // …but the same kind again waits a quarter of an hour.
        director.respond(to: .reordered, open: 5, now: start.addingTimeInterval(200))
        XCTAssertEqual(director.reaction, edited)
        director.respond(to: .reordered, open: 5, now: start.addingTimeInterval(GazzaDirector.sceneRest + 1))
        XCTAssertTrue(GazzaDirector.Event.reordered.lines.contains(director.reaction!.line))
    }

    func testBigMomentsIgnoreTheQuiet() {
        let director = GazzaDirector()
        director.respond(to: .completed, open: 2, done: 1, now: start)
        director.respond(to: .completed, open: 1, done: 2, now: start.addingTimeInterval(2))
        XCTAssertTrue(GazzaDirector.Event.finale.lines.contains(director.reaction!.line))
        director.respond(to: .completed, open: 0, done: 3, now: start.addingTimeInterval(4))
        XCTAssertTrue(GazzaDirector.Event.cleared.lines.contains(director.reaction!.line))
    }

    /// Each scene's lines come round like a deck: none twice until all have been heard,
    /// and a relaunch picks up where the deck left off.
    func testLinesAreDealtLikeADeckAndRememberedAcrossLaunches() {
        let suite = "GazzaMemoryTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let lines = GazzaLines.completed
        var heard: [String] = []
        for _ in 0..<(lines.count / 2) { heard.append(GazzaMemory(defaults: defaults).pick(from: lines, in: "test")) }
        let memory = GazzaMemory(defaults: defaults)
        while heard.count < lines.count { heard.append(memory.pick(from: lines, in: "test")) }
        XCTAssertEqual(Set(heard), Set(lines))
        // A new round, but not opening with the line that ended the last.
        XCTAssertNotEqual(memory.pick(from: lines, in: "test"), heard.last)
    }

    func testEveryRefinedSceneHasLines() {
        for event in GazzaDirector.Event.allCases where event != .drafting {
            XCTAssertFalse(event.lines.isEmpty, "\(event)")
        }
    }
}
