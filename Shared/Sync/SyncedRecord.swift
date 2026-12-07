import CloudKit
import Foundation

/// A local item that syncs as a CloudKit record of its own. To sync a new kind of item:
/// conform it here, list it in `RecordMapper.types`, add a case to `RemoteRecord`, and give
/// `FinitoStore` a place to keep it (`syncedItem(_:)`, `applyRemote`, the snapshot).
/// Adding a field to an existing item takes four edits: its `CodingKeys` and `init(from:)`
/// (Models.swift), and `fill` and `init?(record:id:)` below. Read new fields as optional,
/// as records written by older versions don't have them.
protocol SyncedRecord: Sendable {
    static var recordType: String { get }
    var id: UUID { get }
    /// Writes the item's fields into `record` (fresh, or rebuilt from cached system fields).
    func fill(_ record: CKRecord)
    /// Reads an item from a record of this type; nil if a field it needs is missing.
    init?(record: CKRecord, id: UUID)
    var remote: RemoteRecord { get }
}

extension TaskItem: SyncedRecord {
    static let recordType = "Task"

    func fill(_ record: CKRecord) {
        record["title"] = title as NSString
        record["createdAt"] = createdAt as NSDate
        record["sortKey"] = sortKey as NSNumber
        record["recurrenceID"] = recurrenceID?.uuidString as NSString?
        record["reminder"] = reminder?.storedValue as NSString?
        record["plan"] = plan?.storedValue as NSString?
        record["estimate"] = estimate.map { $0 as NSNumber }
    }

    init?(record: CKRecord, id: UUID) {
        guard let title = record["title"] as? String, let createdAt = record["createdAt"] as? Date else { return nil }
        let sortKey = (record["sortKey"] as? NSNumber)?.doubleValue ?? createdAt.timeIntervalSince1970
        let recurrenceID = (record["recurrenceID"] as? String).flatMap(UUID.init(uuidString:))
        let reminder = (record["reminder"] as? String).flatMap(ReminderLink.init(storedValue:))
        let plan = (record["plan"] as? String).flatMap(TaskPlan.init(storedValue:))
        let estimate = (record["estimate"] as? NSNumber)?.intValue
        self.init(id: id, title: title, createdAt: createdAt, sortKey: sortKey, recurrenceID: recurrenceID,
                  reminder: reminder, plan: plan, estimate: estimate)
    }

    var remote: RemoteRecord { .task(self) }
}

extension FiledItem: SyncedRecord {
    static let recordType = "Filed"

    func fill(_ record: CKRecord) {
        record["title"] = title as NSString
        record["createdAt"] = createdAt as NSDate
        record["filedAt"] = filedAt as NSDate
        record["reminder"] = reminder?.storedValue as NSString?
    }

    init?(record: CKRecord, id: UUID) {
        guard let title = record["title"] as? String, let createdAt = record["createdAt"] as? Date,
              let filedAt = record["filedAt"] as? Date else { return nil }
        let reminder = (record["reminder"] as? String).flatMap(ReminderLink.init(storedValue:))
        self.init(id: id, title: title, createdAt: createdAt, filedAt: filedAt, reminder: reminder)
    }

    var remote: RemoteRecord { .filed(self) }
}

extension TrashedItem: SyncedRecord {
    static let recordType = "Trashed"

    func fill(_ record: CKRecord) {
        record["title"] = title as NSString
        record["createdAt"] = createdAt as NSDate
        record["trashedAt"] = trashedAt as NSDate
        record["reminder"] = reminder?.storedValue as NSString?
    }

    init?(record: CKRecord, id: UUID) {
        guard let title = record["title"] as? String, let createdAt = record["createdAt"] as? Date,
              let trashedAt = record["trashedAt"] as? Date else { return nil }
        let reminder = (record["reminder"] as? String).flatMap(ReminderLink.init(storedValue:))
        self.init(id: id, title: title, createdAt: createdAt, trashedAt: trashedAt, reminder: reminder)
    }

    var remote: RemoteRecord { .trashed(self) }
}

extension Recurrence: SyncedRecord {
    static let recordType = "Recurrence"

    func fill(_ record: CKRecord) {
        record["title"] = title as NSString
        record["rule"] = rule.storedValue as NSString
        record["createdAt"] = createdAt as NSDate
        record["lastDay"] = lastDay as NSDate
    }

    init?(record: CKRecord, id: UUID) {
        guard let title = record["title"] as? String, let createdAt = record["createdAt"] as? Date,
              let rule = (record["rule"] as? String).flatMap(RepeatRule.init(storedValue:)),
              let lastDay = record["lastDay"] as? Date else { return nil }
        self.init(id: id, title: title, rule: rule, createdAt: createdAt, lastDay: lastDay)
    }

    var remote: RemoteRecord { .recurrence(self) }
}
