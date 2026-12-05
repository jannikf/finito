import CloudKit
import XCTest
@testable import Finito

@MainActor
final class SyncTests: XCTestCase {
    private func store() -> FinitoStore { FinitoStore(persistence: nil) }

    func testLocalEditsReportRecordChanges() {
        let s = store()
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        let a = s.add("A")!
        s.rename(a.id, to: "A2")
        let r = s.file(a.id)!
        s.undo(r)
        s.delete(a.id)
        XCTAssertEqual(log, [.save(a.id), .save(a.id), .delete(a.id), .save(r.filedID),
                             .delete(r.filedID), .save(a.id), .save(a.id)])
    }

    func testRemoteDeletionAndRestorationMoveBetweenTodayAndBin() {
        let s = store()
        let task = s.add("Rescue me")!
        var deleted = task
        deleted.deletedAt = .now
        var echoed = false
        s.onLocalChange = { _ in echoed = true }
        s.applyRemote(saved: [.task(deleted)], deleted: [])
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(s.deletedTasks, [deleted])
        XCTAssertTrue(s.allRecordIDs.contains(task.id))
        s.applyRemote(saved: [.task(task)], deleted: [])
        XCTAssertEqual(s.tasks, [task])
        XCTAssertTrue(s.deletedTasks.isEmpty)
        XCTAssertFalse(echoed)
    }

    func testTrashRecordKeepsIdentityAndClearsDeletionDateOnRestore() {
        var task = TaskItem(title: "Rescue me", createdAt: Date(timeIntervalSince1970: 1000), sortKey: 3)
        task.deletedAt = Date(timeIntervalSince1970: 2000)
        let record = CKRecord(recordType: RecordMapper.taskType, recordID: RecordMapper.recordID(task.id))
        RecordMapper.fill(record, with: task)
        XCTAssertEqual(RecordMapper.parse(record), .task(task))
        task.deletedAt = nil
        RecordMapper.fill(record, with: task)
        XCTAssertNil(record["deletedAt"])
        XCTAssertEqual(RecordMapper.parse(record), .task(task))
    }

    func testRemoteHardDeletionAlsoRemovesTrashedRecord() {
        let s = store()
        let task = s.add("Gone")!
        s.delete(task.id)
        s.applyRemote(saved: [], deleted: [task.id])
        XCTAssertTrue(s.deletedTasks.isEmpty)
        XCTAssertFalse(s.allRecordIDs.contains(task.id))
    }

    func testMoveOnlyRekeysTheMovedTask() {
        let s = store()
        ["A", "B", "C", "D"].forEach { s.add($0) }
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        s.move(fromOffsets: IndexSet(integer: 3), toOffset: 1)
        XCTAssertEqual(s.tasks.map(\.title), ["A", "D", "B", "C"])
        XCTAssertEqual(log, [.save(s.tasks[1].id)])
        let keys = s.tasks.map(\.sortKey)
        XCTAssertEqual(keys, keys.sorted())
    }

    func testManyMovesStayOrdered() {
        let s = store()
        ["A", "B", "C"].forEach { s.add($0) }
        // Repeatedly squeeze between the same two neighbours until precision runs out.
        for _ in 0..<80 { s.move(fromOffsets: IndexSet(integer: 2), toOffset: 1) }
        let keys = s.tasks.map(\.sortKey)
        XCTAssertEqual(Set(keys).count, 3)
        XCTAssertEqual(keys, keys.sorted())
    }

    func testRemoteChangesMergeAndKeepOrder() {
        let s = store()
        ["A", "B"].forEach { s.add($0) }
        var echoed = false
        s.onLocalChange = { _ in echoed = true }
        let a = s.tasks[0], b = s.tasks[1]
        // Another device inserted X between A and B, and completed B.
        let x = TaskItem(title: "X", createdAt: .now, sortKey: (a.sortKey + b.sortKey) / 2)
        let done = FiledItem(id: UUID(), title: "B", createdAt: b.createdAt, filedAt: .now)
        s.applyRemote(saved: [.task(x), .filed(done)], deleted: [b.id])
        XCTAssertEqual(s.tasks.map(\.title), ["A", "X"])
        XCTAssertEqual(s.filedToday.map(\.title), ["B"])
        XCTAssertFalse(echoed, "remote changes must not be re-uploaded")
    }

    func testOldFilesWithoutSortKeysKeepTheirOrder() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("legacy-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let legacy = """
        {"tasks":[{"id":"\(UUID())","title":"First","createdAt":"2026-12-01T09:00:00Z"},
                  {"id":"\(UUID())","title":"Second","createdAt":"2026-11-30T09:00:00Z"}],"filed":[]}
        """
        try Data(legacy.utf8).write(to: url)
        let s = FinitoStore(persistence: FinitoPersistence(url: url))
        XCTAssertEqual(s.tasks.map(\.title), ["First", "Second"])
        XCTAssertEqual(s.tasks.map(\.sortKey), [0, 1])
    }

    func testRecordRoundTrip() throws {
        let task = TaskItem(title: "Call Mom", createdAt: Date(timeIntervalSince1970: 1_000), sortKey: 2.5)
        let record = CKRecord(recordType: RecordMapper.taskType, recordID: RecordMapper.recordID(task.id))
        RecordMapper.fill(record, with: task)
        XCTAssertEqual(RecordMapper.parse(record), .task(task))

        let item = FiledItem(id: UUID(), title: "Laundry", createdAt: Date(timeIntervalSince1970: 5), filedAt: Date(timeIntervalSince1970: 9))
        let filed = CKRecord(recordType: RecordMapper.filedType, recordID: RecordMapper.recordID(item.id))
        RecordMapper.fill(filed, with: item)
        XCTAssertEqual(RecordMapper.parse(filed), .filed(item))

        let restored = try XCTUnwrap(RecordMapper.decodeSystemFields(RecordMapper.encodeSystemFields(of: filed)))
        XCTAssertEqual(restored.recordID, filed.recordID)
        XCTAssertEqual(restored.recordType, RecordMapper.filedType)
    }
}
