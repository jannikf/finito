import XCTest
@testable import Finito

/// Ticks left by the widget, filing under the widget's id, and reopening a finished task.
@MainActor
final class WidgetTickTests: XCTestCase {
    private let time = Date(timeIntervalSince1970: 100_000)

    private func store(persisted: Bool = false) throws -> FinitoStore {
        guard persisted else { return FinitoStore(persistence: nil, now: { [time] in time }) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let persistence = FinitoPersistence(url: dir.appendingPathComponent("finito.json"))
        return FinitoStore(persistence: persistence, now: { [time] in time })
    }

    override func tearDown() {
        for tick in WidgetTicks.all() where tick.title.hasPrefix("WidgetTickTests") {
            WidgetTicks.remove(tick.taskID)
        }
        super.tearDown()
    }

    // MARK: Filing under the widget's id

    func testFilingUsesTheGivenIDAndTime() throws {
        let s = try store()
        let a = s.add("A")!
        let filedID = UUID(), at = time.addingTimeInterval(-60)
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        s.file(a.id, filedID: filedID, at: at)
        XCTAssertEqual(s.filed.map(\.id), [filedID])
        XCTAssertEqual(s.filed.first?.filedAt, at)
        XCTAssertEqual(log, [.delete(a.id), .save(filedID)])
    }

    func testFilingWithoutSyncingSendsNothing() throws {
        let s = try store()
        let a = s.add("A")!
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        s.file(a.id, syncs: false)
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(s.filed.count, 1)
        XCTAssertTrue(log.isEmpty, "iCloud already has it from the widget")
    }

    func testFiledStaysInTimeOrderWhenATickArrivesLate() throws {
        let s = try store()
        let a = s.add("A")!, b = s.add("B")!
        s.file(b.id)                                              // now
        s.file(a.id, at: time.addingTimeInterval(-120))           // ticked earlier, in the widget
        XCTAssertEqual(s.filed.map(\.title), ["A", "B"])
    }

    // MARK: Applying the widget's ticks

    func testTicksAreFiledAndThenCleared() throws {
        let s = try store(persisted: true)
        let sent = s.add("WidgetTickTests sent")!
        let unsent = s.add("WidgetTickTests unsent")!
        s.add("Stays")
        let sentTick = WidgetTick(taskID: sent.id, filedID: UUID(), title: sent.title,
                                  createdAt: sent.createdAt, filedAt: time, sent: true)
        let unsentTick = WidgetTick(taskID: unsent.id, filedID: UUID(), title: unsent.title,
                                    createdAt: unsent.createdAt, filedAt: time)
        WidgetTicks.save(sentTick)
        WidgetTicks.save(unsentTick)
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }

        s.applyWidgetTicks()

        XCTAssertEqual(s.tasks.map(\.title), ["Stays"])
        XCTAssertEqual(Set(s.filed.map(\.id)), [sentTick.filedID, unsentTick.filedID])
        XCTAssertEqual(log, [.delete(unsent.id), .save(unsentTick.filedID)],
                       "Only the tick the widget couldn't send goes to iCloud")
        XCTAssertFalse(WidgetTicks.all().contains { $0.taskID == sent.id || $0.taskID == unsent.id })
    }

    func testATickForATaskThatsGoneIsDropped() throws {
        let s = try store(persisted: true)
        s.add("Stays")
        let gone = UUID()
        WidgetTicks.save(WidgetTick(taskID: gone, filedID: UUID(), title: "WidgetTickTests gone",
                                    createdAt: time, filedAt: time))
        s.applyWidgetTicks()
        XCTAssertEqual(s.tasks.map(\.title), ["Stays"])
        XCTAssertTrue(s.filed.isEmpty)
        XCTAssertFalse(WidgetTicks.all().contains { $0.taskID == gone })
    }

    func testMarkingSentLeavesAFiledTickAlone() {
        let id = UUID()
        WidgetTicks.markSent(id)
        XCTAssertFalse(WidgetTicks.all().contains { $0.taskID == id }, "Doesn't bring back a tick the app cleared")
    }

    // MARK: Reopening

    func testReopeningPutsAFinishedTaskBackAtTheEnd() throws {
        let s = try store()
        let a = s.add("A")!
        s.add("B")
        let filedID = s.file(a.id)!.filedID
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        let reopened = s.reopen(filedID)!
        XCTAssertEqual(s.tasks.map(\.title), ["B", "A"])
        XCTAssertTrue(s.filed.isEmpty)
        XCTAssertEqual(reopened.createdAt, a.createdAt)
        XCTAssertNotEqual(reopened.id, filedID, "A fresh task, so it never shares a record id with the finished one")
        XCTAssertEqual(log, [.delete(filedID), .save(reopened.id)])
    }

    func testReopeningSomethingUnknownDoesNothing() throws {
        let s = try store()
        s.add("A")
        XCTAssertNil(s.reopen(UUID()))
        XCTAssertEqual(s.tasks.map(\.title), ["A"])
    }
}
