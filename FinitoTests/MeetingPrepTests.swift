import XCTest
@testable import Finito

/// Prep tasks for today's meetings (#15).
@MainActor
final class MeetingPrepTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_796_640_000)

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "meetingPrepAnswered")
        UserDefaults.standard.removeObject(forKey: Feature.estimates.key)
        super.tearDown()
    }

    private func meeting(_ title: String, inMinutes m: Double, id: String = UUID().uuidString) -> MeetingPrep.Meeting {
        let start = now.addingTimeInterval(m * 60)
        return MeetingPrep.Meeting(key: MeetingPrep.key(eventID: id, start: start), title: title, start: start)
    }

    func testOffersTheSoonestMeetingWithTimeToPrep() {
        let soon = meeting("Standup", inMinutes: 10)
        let later = meeting("Design review", inMinutes: 90)
        let last = meeting("1:1", inMinutes: 200)
        XCTAssertEqual(MeetingPrep.offer(meetings: [soon, later, last], tasks: [], answered: [], now: now), later,
                       "Ten minutes is too late to prep")
    }

    func testAnsweredOrAlreadyPlannedMeetingsAreNotOfferedAgain() {
        let review = meeting("Design review", inMinutes: 90)
        let oneOnOne = meeting("1:1", inMinutes: 200)
        XCTAssertEqual(MeetingPrep.offer(meetings: [review, oneOnOne], tasks: [], answered: [review.key], now: now), oneOnOne)
        let task = TaskItem(title: "Slides for design review", createdAt: now)
        XCTAssertEqual(MeetingPrep.offer(meetings: [review, oneOnOne], tasks: [task], answered: [], now: now), oneOnOne)
        XCTAssertNil(MeetingPrep.offer(meetings: [meeting("", inMinutes: 60)], tasks: [], answered: [], now: now))
    }

    func testEachDayOfARepeatingMeetingIsItsOwn() {
        let monday = MeetingPrep.key(eventID: "standup", start: now)
        let tuesday = MeetingPrep.key(eventID: "standup", start: now.addingTimeInterval(86_400))
        XCTAssertNotEqual(monday, tuesday)
    }

    func testAddingPrepAddsAnEstimatedTaskAndAnswers() {
        let s = FinitoStore(persistence: nil, now: { self.now })
        let review = meeting("Design review", inMinutes: 90)
        let task = s.addPrep(for: review)
        XCTAssertEqual(task?.title, "Prep for Design review")
        XCTAssertEqual(s.task(task!.id)?.estimate, 15)
        XCTAssertTrue(MeetingPrep.answered.contains(review.key))
        XCTAssertNil(MeetingPrep.offer(meetings: [review], tasks: s.tasks, answered: [], now: now))
    }

    func testNoEstimateWhenEstimatesAreOff() {
        UserDefaults.standard.set(false, forKey: Feature.estimates.key)
        let s = FinitoStore(persistence: nil, now: { self.now })
        let task = s.addPrep(for: meeting("Design review", inMinutes: 90))
        XCTAssertNil(s.task(task!.id)?.estimate)
    }
}
