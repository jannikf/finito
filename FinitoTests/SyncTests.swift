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
        let trashID = s.delete(a.id)!
        XCTAssertEqual(log, [.save(a.id), .save(a.id), .delete(a.id), .save(r.filedID),
                             .delete(r.filedID), .save(a.id), .delete(a.id), .save(trashID)])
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

    func testEveryRegisteredTypeRoundTrips() {
        let at = Date(timeIntervalSince1970: 50)
        let items: [any SyncedRecord] = [
            TaskItem(title: "Task", createdAt: at, sortKey: 4),
            FiledItem(id: UUID(), title: "Filed", createdAt: at, filedAt: at),
            TrashedItem(id: UUID(), title: "Trashed", createdAt: at, trashedAt: at),
            Recurrence(id: UUID(), title: "Water the plants", rule: .weekly(weekday: 2), createdAt: at, lastDay: at),
            TaskItem(title: "Copy", createdAt: at, sortKey: 1, recurrenceID: UUID()),
        ]
        XCTAssertEqual(Set(RecordMapper.types.map { $0.recordType }), Set(items.map { type(of: $0).recordType }))
        for item in items {
            let record = CKRecord(recordType: type(of: item).recordType, recordID: RecordMapper.recordID(item.id))
            item.fill(record)
            XCTAssertEqual(RecordMapper.parse(record), item.remote)
        }
    }

    func testRecordsOfUnknownTypesOrMissingFieldsAreSkipped() {
        let id = UUID()
        let unknown = CKRecord(recordType: "Mystery", recordID: RecordMapper.recordID(id))
        unknown["title"] = "?" as NSString
        unknown["createdAt"] = Date() as NSDate
        XCTAssertNil(RecordMapper.parse(unknown))

        let filed = CKRecord(recordType: RecordMapper.filedType, recordID: RecordMapper.recordID(id))
        filed["title"] = "No date" as NSString
        filed["createdAt"] = Date() as NSDate
        XCTAssertNil(RecordMapper.parse(filed))
    }

    func testStoreFindsEveryKindOfSyncedItem() {
        let s = FinitoStore(persistence: nil)
        let a = s.add("Open")!, b = s.add("Done")!, c = s.add("Gone")!
        _ = s.file(b.id)
        let trashID = s.delete(c.id)!
        XCTAssertTrue(s.syncedItem(a.id) is TaskItem)
        XCTAssertTrue(s.syncedItem(s.filed[0].id) is FiledItem)
        XCTAssertTrue(s.syncedItem(trashID) is TrashedItem)
        XCTAssertNil(s.syncedItem(UUID()))
    }

    // MARK: Development vs Production on one device (#60)

    private func stateFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testFreshDeviceUploadsItsTasks() throws {
        let folder = try stateFolder()
        for env in [CloudEnvironment.development, .production] {
            let state = folder.appendingPathComponent(env.stateFileName)
            XCTAssertFalse(CloudSync.syncedWithOtherEnvironment(stateURL: state, current: env))
        }
    }

    func testReleaseBuildAfterXcodeBuildDropsTestTasks() throws {
        let folder = try stateFolder()
        try Data().write(to: folder.appendingPathComponent(CloudEnvironment.development.stateFileName))
        let production = folder.appendingPathComponent(CloudEnvironment.production.stateFileName)
        XCTAssertTrue(CloudSync.syncedWithOtherEnvironment(stateURL: production, current: .production))
    }

    func testXcodeBuildAfterReleaseBuildLeavesRealTasksInProduction() throws {
        let folder = try stateFolder()
        try Data().write(to: folder.appendingPathComponent(CloudEnvironment.production.stateFileName))
        let development = folder.appendingPathComponent(CloudEnvironment.development.stateFileName)
        XCTAssertTrue(CloudSync.syncedWithOtherEnvironment(stateURL: development, current: .development))
    }

    func testOwnStateFileIsNotTheOtherEnvironment() throws {
        let folder = try stateFolder()
        let production = folder.appendingPathComponent(CloudEnvironment.production.stateFileName)
        try Data().write(to: production)
        XCTAssertFalse(CloudSync.syncedWithOtherEnvironment(stateURL: production, current: .production))
    }

    func testDroppingLocalTasksDoesNotDeleteThemFromICloud() {
        let s = store()
        ["A", "B"].forEach { s.add($0) }
        var log: [RecordChange] = []
        s.onLocalChange = { log += $0 }
        s.applyRemote(saved: [], deleted: s.allRecordIDs)
        XCTAssertTrue(s.tasks.isEmpty)
        XCTAssertEqual(log, [], "dropping local copies must not send deletes to iCloud")
    }
}
