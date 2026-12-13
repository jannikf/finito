import CloudKit
import CoreTransferable
import Foundation

/// The shared list: started by one person as a zone of their own ("Shared") and shared as a
/// whole; joined by the others through the invitation, after which it's in their shared
/// database. Tasks are put on it one by one (`FinitoStore.setShared`).
extension CloudSync {
    private var shareID: CKRecord.ID? {
        guard let list = store.sharedList else { return nil }
        return CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: RecordMapper.zone(list))
    }

    private func database(for list: ListZone) -> CKDatabase {
        list.isOwn ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    /// Looks up the share, and so who the list is with.
    func refreshShare() async {
        guard let list = store.sharedList, let shareID else {
            share = nil
            sharedWith = []
            return
        }
        do {
            let found = try await database(for: list).record(for: shareID) as? CKShare
            show(found, ownList: list.isOwn)
        } catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
            // Not shared (yet, or any more): for its owner the list is still there to invite to.
            show(nil, ownList: list.isOwn)
            if !list.isOwn { store.leaveSharedList() }
        } catch {
            log.error("Couldn't look up the share: \(error.localizedDescription)")
        }
    }

    private func show(_ found: CKShare?, ownList: Bool) {
        share = found
        guard let found else { sharedWith = []; return }
        let people = ownList
            ? found.participants.filter { $0.role != .owner && $0.acceptanceStatus == .accepted }
            : found.participants.filter { $0.role == .owner }
        sharedWith = people.map { participant in
            participant.userIdentity.nameComponents.map {
                PersonNameComponentsFormatter.localizedString(from: $0, style: .default)
            } ?? participant.userIdentity.lookupInfo?.emailAddress ?? String(localized: "Someone")
        }
    }

    /// The share to invite people with: the user's own shared list, started if need be.
    func prepareShare() async throws -> CKShare {
        let zoneID = RecordMapper.zone(.ownShared)
        let database = container.privateCloudDatabase
        _ = try await database.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
        let id = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
        if let existing = try? await database.record(for: id) as? CKShare {
            store.joinSharedList(.ownShared)
            share = existing
            return existing
        }
        let share = CKShare(recordZoneID: zoneID)
        share[CKShare.SystemFieldKey.title] = String(localized: "Finito shared list") as NSString
        share.publicPermission = .none
        let (saved, _) = try await database.modifyRecords(saving: [share], deleting: [])
        let made: CKShare
        switch saved[id] {
        case .success(let record as CKShare)?:
            made = record
        case .failure(let error)?:
            // Often "can't create type cloudkit.share in Production": deploy the schema (see CloudSchemaSeed).
            log.error("Couldn't save the share: \(error.localizedDescription)")
            throw error
        default:
            log.error("Couldn't save the share: no record came back")
            throw CKError(.internalError)
        }
        // Only now is there a list to put tasks on: a failed share leaves Settings as it was.
        store.joinSharedList(.ownShared)
        self.share = made
        return made
    }

    /// Accepts an invitation that was opened: the list joins Today, the old one (if any) goes.
    func accept(_ metadata: CKShare.Metadata) async {
        let zoneID = metadata.share.recordID.zoneID
        // Opened by its owner: it's already theirs.
        guard metadata.participantRole != .owner else { return }
        do {
            _ = try await container.accept([metadata])
            store.joinSharedList(ListZone(name: zoneID.zoneName, owner: zoneID.ownerName))
            show(metadata.share, ownList: false)
            await fetchNow()
        } catch {
            log.error("Couldn't accept the share: \(error.localizedDescription)")
        }
    }

    /// The owner stops sharing: the shared tasks come home to the user's own list, the zone
    /// goes, and with it everyone else's access.
    func stopSharing() async {
        guard store.sharedList?.isOwn == true else { return }
        store.bringHomeSharedList()
        do {
            _ = try await container.privateCloudDatabase.modifyRecordZones(
                saving: [], deleting: [RecordMapper.zone(.ownShared)])
        } catch {
            log.error("Couldn't remove the shared list: \(error.localizedDescription)")
        }
        clearZoneBookkeeping(.ownShared)
        store.leaveSharedList()
        share = nil
        sharedWith = []
    }

    /// Someone who joined leaves: their access ends; the list is the owner's to keep.
    func leaveSharedList() async {
        guard let list = store.sharedList, !list.isOwn, let shareID else { return }
        do {
            _ = try await container.sharedCloudDatabase.modifyRecords(saving: [], deleting: [shareID])
        } catch {
            log.error("Couldn't leave the shared list: \(error.localizedDescription)")
        }
        clearZoneBookkeeping(list)
        store.leaveSharedList()
        share = nil
        sharedWith = []
    }

    private func clearZoneBookkeeping(_ list: ListZone) {
        for (name, zone) in state.zones where zone == list {
            state.zones[name] = nil
            state.systemFields[name] = nil
        }
        persist()
    }
}

#if !os(watchOS)
/// What the share sheet sends to invite someone to the shared list. (The watch syncs the
/// list, but doesn't invite.)
struct SharedListInvite: Transferable, Sendable {
    let container: CKContainer
    let prepare: @Sendable () async throws -> CKShare

    static var transferRepresentation: some TransferRepresentation {
        CKShareTransferRepresentation { invite in
            .prepareShare(container: invite.container, preparationHandler: invite.prepare)
        }
    }
}

extension CloudSync {
    /// For the share sheet: starts the list if need be, then invites.
    var invite: SharedListInvite {
        SharedListInvite(container: container) { [weak self] in
            guard let self else { throw CKError(.internalError) }
            return try await self.prepareShare()
        }
    }
}
#endif
