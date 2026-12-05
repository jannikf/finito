import CloudKit
import Foundation

/// Converts between local items and CloudKit records. Pure, so it can be tested.
enum RecordMapper {
    static let zoneID = CKRecordZone.ID(zoneName: "Finito", ownerName: CKCurrentUserDefaultName)
    static let taskType = "Task"
    static let filedType = "Filed"
    static let trashedType = "Trashed"

    static func recordID(_ id: UUID) -> CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: zoneID)
    }

    /// Fills `record` (fresh, or rebuilt from cached system fields) with the item's fields.
    static func fill(_ record: CKRecord, with task: TaskItem) {
        record["title"] = task.title as NSString
        record["createdAt"] = task.createdAt as NSDate
        record["sortKey"] = task.sortKey as NSNumber
    }

    static func fill(_ record: CKRecord, with item: FiledItem) {
        record["title"] = item.title as NSString
        record["createdAt"] = item.createdAt as NSDate
        record["filedAt"] = item.filedAt as NSDate
    }

    static func fill(_ record: CKRecord, with item: TrashedItem) {
        record["title"] = item.title as NSString
        record["createdAt"] = item.createdAt as NSDate
        record["trashedAt"] = item.trashedAt as NSDate
    }

    static func parse(_ record: CKRecord) -> RemoteRecord? {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let title = record["title"] as? String,
              let createdAt = record["createdAt"] as? Date else { return nil }
        switch record.recordType {
        case taskType:
            let sortKey = (record["sortKey"] as? NSNumber)?.doubleValue ?? createdAt.timeIntervalSince1970
            return .task(TaskItem(id: id, title: title, createdAt: createdAt, sortKey: sortKey))
        case filedType:
            guard let filedAt = record["filedAt"] as? Date else { return nil }
            return .filed(FiledItem(id: id, title: title, createdAt: createdAt, filedAt: filedAt))
        case trashedType:
            guard let trashedAt = record["trashedAt"] as? Date else { return nil }
            return .trashed(TrashedItem(id: id, title: title, createdAt: createdAt, trashedAt: trashedAt))
        default:
            return nil
        }
    }

    static func encodeSystemFields(of record: CKRecord) -> Data {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        return coder.encodedData
    }

    static func decodeSystemFields(_ data: Data) -> CKRecord? {
        guard let coder = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        coder.requiresSecureCoding = true
        defer { coder.finishDecoding() }
        return CKRecord(coder: coder)
    }
}
