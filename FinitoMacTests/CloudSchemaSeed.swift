import CloudKit
import XCTest

/// Teaches CloudKit's Development schema every record type and field Finito syncs, so they can
/// be deployed to Production. Development only learns a field when a record with it is saved,
/// and a field the app has never written can't be deployed; without it in Production, the App
/// Store and released Mac apps can't save it.
///
/// Saves one record of each type, with every field set, and a zone-wide share (for shared lists)
/// into a zone of its own in the signed-in account's private Development database, then deletes
/// the zone (the schema keeps the types and fields).
/// Only runs when asked:
///
///     TEST_RUNNER_FINITO_SEED_SCHEMA=1 xcodebuild test -scheme FinitoMac \
///       -destination 'platform=macOS' -only-testing:FinitoMacTests/CloudSchemaSeed
///
/// Keep the fields in step with `SyncedRecord.swift`.
final class CloudSchemaSeed: XCTestCase {
    func testSeedDevelopmentSchema() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["FINITO_SEED_SCHEMA"] == "1",
                          "Set TEST_RUNNER_FINITO_SEED_SCHEMA=1 to write the schema to Development.")
        let container = CKContainer(identifier: "iCloud.app.finito.Finito")
        let status = try await container.accountStatus()
        XCTAssertEqual(status, CKAccountStatus.available, "Sign in to iCloud on this Mac first.")
        let database = container.privateCloudDatabase
        let zone = CKRecordZone(zoneName: "FinitoSchemaSeed")
        _ = try await database.save(zone)

        func record(_ type: String, _ fields: [String: CKRecordValue]) -> CKRecord {
            let record = CKRecord(recordType: type, recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zone.zoneID))
            for (key, value) in fields { record[key] = value }
            return record
        }
        let now = Date() as NSDate
        let text = "Schema" as NSString
        let records = [
            record("Task", ["title": text, "createdAt": now, "sortKey": NSNumber(value: 1.5),
                            "recurrenceID": UUID().uuidString as NSString, "reminder": text,
                            "plan": text, "estimate": NSNumber(value: 30)]),
            record("Filed", ["title": text, "createdAt": now, "filedAt": now, "reminder": text]),
            record("Trashed", ["title": text, "createdAt": now, "trashedAt": now, "reminder": text]),
            record("Recurrence", ["title": text, "rule": text, "createdAt": now, "lastDay": now]),
        ]
        let (saved, _) = try await database.modifyRecords(saving: records, deleting: [])
        for (id, result) in saved {
            if case .failure(let error) = result { XCTFail("\(id.recordName): \(error)") }
        }
        // A shared list is a zone-wide share: saving one teaches the schema `cloudkit.share`,
        // without which Production can't make the share link ("Couldn't Add People").
        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldKey.title] = text
        let (sharedSaved, _) = try await database.modifyRecords(saving: [share], deleting: [])
        for (id, result) in sharedSaved {
            if case .failure(let error) = result { XCTFail("share \(id.recordName): \(error)") }
        }
        _ = try await database.deleteRecordZone(withID: zone.zoneID)
    }
}
