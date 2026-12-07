import CloudKit
import Foundation

/// Converts between local items and CloudKit records. Pure, so it can be tested.
enum RecordMapper {
    static let zoneID = CKRecordZone.ID(zoneName: "Finito", ownerName: CKCurrentUserDefaultName)
    /// Every kind of item that syncs (`SyncedRecord`).
    static let types: [any SyncedRecord.Type] = [TaskItem.self, FiledItem.self, TrashedItem.self, Recurrence.self]
    static let taskType = TaskItem.recordType
    static let filedType = FiledItem.recordType
    static let trashedType = TrashedItem.recordType

    static func recordID(_ id: UUID) -> CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: zoneID)
    }

    /// The record's id in its zone: the user's own, or the shared list's.
    static func recordID(_ id: UUID, in list: ListZone?) -> CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: zone(list))
    }

    static func zone(_ list: ListZone?) -> CKRecordZone.ID {
        guard let list else { return zoneID }
        return CKRecordZone.ID(zoneName: list.name, ownerName: list.owner)
    }

    /// The shared list a zone is, or nil for the user's own private zone.
    static func list(of zone: CKRecordZone.ID) -> ListZone? {
        zone == zoneID ? nil : ListZone(name: zone.zoneName, owner: zone.ownerName)
    }

    /// A record's item, knowing which list it's on from its zone.
    static func parse(_ record: CKRecord, list: ListZone?) -> RemoteRecord? {
        switch parse(record) {
        case .task(var t)?:
            t.list = list
            return .task(t)
        case .filed(var f)?:
            f.list = list
            return .filed(f)
        // Repeats and the trash are only ever the user's own.
        case let other?: return list == nil ? other : nil
        case nil: return nil
        }
    }

    /// Fills `record` (fresh, or rebuilt from cached system fields) with the item's fields.
    static func fill(_ record: CKRecord, with item: some SyncedRecord) {
        item.fill(record)
    }

    /// The item a record from iCloud holds, by its record type; nil for an unknown type or a
    /// record missing a field its type needs.
    static func parse(_ record: CKRecord) -> RemoteRecord? {
        guard let id = UUID(uuidString: record.recordID.recordName),
              let type = types.first(where: { $0.recordType == record.recordType }) else { return nil }
        return type.init(record: record, id: id)?.remote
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
