import CloudKit
import XCTest
@testable import Finito

@MainActor
final class SharedListTests: XCTestCase {
    private let joined = ListZone(name: "Shared", owner: "_abc123")

    func testTheOwnOwnerIsCloudKitsDefault() {
        XCTAssertEqual(ListZone.ownOwner, CKCurrentUserDefaultName)
        XCTAssertTrue(ListZone.ownShared.isOwn)
        XCTAssertFalse(joined.isOwn)
    }

    func testZonesMapBothWays() {
        XCTAssertNil(RecordMapper.list(of: RecordMapper.zoneID))
        XCTAssertEqual(RecordMapper.list(of: RecordMapper.zone(joined)), joined)
        let id = UUID()
        XCTAssertEqual(RecordMapper.recordID(id, in: nil), RecordMapper.recordID(id))
        XCTAssertEqual(RecordMapper.recordID(id, in: joined).zoneID.ownerName, "_abc123")
    }

    func testARecordKnowsItsListFromItsZone() {
        let task = TaskItem(title: "Milk", createdAt: Date(), sortKey: 1)
        let record = CKRecord(recordType: TaskItem.recordType, recordID: RecordMapper.recordID(task.id, in: joined))
        task.fill(record)
        guard case .task(let parsed)? = RecordMapper.parse(record, list: joined) else { return XCTFail() }
        XCTAssertEqual(parsed.list, joined)
        // Repeats are only ever the user's own.
        let r = Recurrence(id: UUID(), title: "R", rule: .daily, createdAt: Date(), lastDay: Date())
        let rr = CKRecord(recordType: Recurrence.recordType, recordID: RecordMapper.recordID(r.id, in: joined))
        r.fill(rr)
        XCTAssertNil(RecordMapper.parse(rr, list: joined))
    }

    func testPuttingATaskOnTheSharedListAndBack() {
        let s = FinitoStore(persistence: nil)
        var changes: [RecordChange] = []
        s.onLocalChange = { changes += $0 }
        let a = s.add("A")!, milk = s.add("Milk")!, c = s.add("C")!
        XCTAssertFalse(s.canShare(milk.id))
        XCTAssertNil(s.setShared(milk.id, true))
        s.joinSharedList(joined)
        XCTAssertTrue(s.canShare(milk.id))
        changes = []
        let sharedID = s.setShared(milk.id, true)!
        XCTAssertNotEqual(sharedID, milk.id)
        XCTAssertEqual(s.tasks.map(\.title), ["A", "Milk", "C"])
        XCTAssertEqual(s.task(sharedID)?.list, joined)
        XCTAssertEqual(s.listZone(of: sharedID), joined)
        XCTAssertEqual(changes, [.delete(milk.id), .save(sharedID)])
        // Finished, it stays on the list, so both see it done.
        let receipt = s.file(sharedID)!
        XCTAssertEqual(s.filedItem(receipt.filedID)?.list, joined)
        s.undo(receipt)
        let homeID = s.setShared(sharedID, false)!
        XCTAssertNil(s.task(homeID)?.list)
        XCTAssertNotNil(s.task(a.id)); XCTAssertNotNil(s.task(c.id))
    }

    func testRepeatsAndRemindersStayPrivate() {
        let s = FinitoStore(persistence: nil)
        s.joinSharedList(joined)
        let t = s.add("Daily")!
        s.setRepeat(t.id, to: .daily)
        XCTAssertFalse(s.canShare(t.id))
        XCTAssertNil(s.setShared(t.id, true))
    }

    func testLeavingTakesTheSharedTasksOffThisDevice() {
        let s = FinitoStore(persistence: nil)
        s.joinSharedList(joined)
        _ = s.add("Mine")
        let other = TaskItem(title: "Theirs", createdAt: Date(), sortKey: 5, list: joined)
        s.applyRemote(saved: [.task(other)], deleted: [])
        XCTAssertEqual(s.tasks.count, 2)
        s.leaveSharedList()
        XCTAssertEqual(s.tasks.map(\.title), ["Mine"])
        XCTAssertNil(s.sharedList)
    }

    func testStoppingBringsTheTasksHome() {
        let s = FinitoStore(persistence: nil)
        s.joinSharedList(.ownShared)
        let t = s.add("Ours")!
        let shared = s.setShared(t.id, true)!
        s.bringHomeSharedList()
        s.leaveSharedList()
        XCTAssertEqual(s.tasks.map(\.title), ["Ours"])
        XCTAssertNil(s.tasks.first?.list)
        XCTAssertNotEqual(s.tasks.first?.id, shared)
    }

    func testTheListIsSaved() throws {
        let task = TaskItem(title: "Milk", createdAt: Date(), list: joined)
        let snap = FinitoSnapshot(tasks: [task], filed: [], sharedList: joined)
        let back = try JSONDecoder().decode(FinitoSnapshot.self, from: JSONEncoder().encode(snap))
        XCTAssertEqual(back.sharedList, joined)
        XCTAssertEqual(back.tasks.first?.list, joined)
    }
}
