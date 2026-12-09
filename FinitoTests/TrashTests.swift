import CloudKit
import XCTest
@testable import Finito

@MainActor
final class TrashTests: XCTestCase {
    private func store(at time: Date = Date(timeIntervalSince1970: 100_000)) -> FinitoStore {
        FinitoStore(persistence: nil, now: { time })
    }

    func testDeletingPutsTheTaskInTheTrash() {
        let s = store()
        let a = s.add("Call Mom")!
        s.delete(a.id)
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(s.trashed.map(\.title), ["Call Mom"])
        XCTAssertEqual(s.trashed.first?.trashedAt, Date(timeIntervalSince1970: 100_000))
    }

    func testNewestDeletedComesFirst() {
        let s = store()
        let a = s.add("A")!, b = s.add("B")!
        s.delete(a.id)
        s.delete(b.id)
        XCTAssertEqual(s.trashed.map(\.title), ["B", "A"])
    }

    func testRestoringAddsTheTaskToTheEndOfToday() {
        let s = store()
        let a = s.add("A")!
        s.add("B")
        let trashID = s.delete(a.id)!
        s.add("C")
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        let restored = s.restoreFromTrash(trashID)!
        XCTAssertEqual(s.tasks.map(\.title), ["B", "C", "A"])
        XCTAssertTrue(s.trashed.isEmpty)
        XCTAssertNotEqual(restored.id, a.id, "A fresh task, so it syncs as a new record")
        XCTAssertEqual(log, [.delete(trashID), .save(restored.id)])
    }

    func testUndoTakesTheTaskBackOutOfTheTrash() {
        let s = store()
        let a = s.add("A")!
        let trashID = s.delete(a.id)
        s.restore(a, trashID: trashID)
        XCTAssertEqual(s.tasks.map(\.id), [a.id])
        XCTAssertTrue(s.trashed.isEmpty)
    }

    func testTrashIsSavedAndOldFilesLoadWithoutOne() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("finito.json")
        let persistence = FinitoPersistence(url: url)

        // A file from before the trash existed.
        try Data(#"{"tasks":[],"filed":[]}"#.utf8).write(to: url)
        XCTAssertEqual(FinitoStore(persistence: persistence).trashed, [])

        let s = FinitoStore(persistence: persistence)
        let a = s.add("Keep me")!
        s.delete(a.id)
        FinitoPersistence.flush()
        XCTAssertEqual(FinitoStore(persistence: persistence).trashed.map(\.title), ["Keep me"])
    }

    func testRemoteTrashMerges() {
        let s = store()
        let item = TrashedItem(id: UUID(), title: "From the Mac", createdAt: .distantPast, trashedAt: Date(timeIntervalSince1970: 7))
        s.applyRemote(saved: [.trashed(item)], deleted: [])
        XCTAssertEqual(s.trashed, [item])
        s.applyRemote(saved: [], deleted: [item.id])
        XCTAssertTrue(s.trashed.isEmpty)
    }

    func testTrashedRecordRoundTrip() {
        let item = TrashedItem(id: UUID(), title: "Kettle", createdAt: Date(timeIntervalSince1970: 3), trashedAt: Date(timeIntervalSince1970: 8))
        let record = CKRecord(recordType: RecordMapper.trashedType, recordID: RecordMapper.recordID(item.id))
        RecordMapper.fill(record, with: item)
        XCTAssertEqual(RecordMapper.parse(record), .trashed(item))
    }

    func testTrashKeepsTasksForThirtyDays() {
        var time = Date(timeIntervalSince1970: 1_000_000)
        let s = FinitoStore(persistence: nil, now: { time })
        var sent: [RecordChange] = []
        s.onLocalChange = { sent += $0 }
        let old = s.add("Old")!, recent = s.add("Recent")!
        s.delete(old.id)
        let oldTrashID = s.trashed[0].id
        time += 20 * 86_400
        s.delete(recent.id)

        time += 9 * 86_400
        sent = []
        s.refreshDay()
        XCTAssertEqual(s.trashed.map(\.title), ["Recent", "Old"])
        XCTAssertTrue(sent.isEmpty)

        time += 2 * 86_400
        s.refreshDay()
        XCTAssertEqual(s.trashed.map(\.title), ["Recent"])
        XCTAssertEqual(sent, [.delete(oldTrashID)])
    }

    func testEmptyTrashDeletesEverythingForGood() {
        let s = store()
        var sent: [RecordChange] = []
        s.onLocalChange = { sent += $0 }
        let a = s.add("A")!, b = s.add("B")!
        s.delete(a.id); s.delete(b.id)
        let ids = s.trashed.map(\.id)
        sent = []
        s.emptyTrash()
        XCTAssertTrue(s.trashed.isEmpty)
        XCTAssertEqual(sent, ids.map { .delete($0) })
        sent = []
        s.emptyTrash()
        XCTAssertTrue(sent.isEmpty)
    }
}
