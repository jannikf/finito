import CloudKit
import Foundation
import Observation
import os

/// Keeps the store in step with iCloud using CKSyncEngine. Each task and each completed task
/// is its own record, so edits on different devices merge.
///
/// The user's own tasks live in the private database's "Finito" zone. The shared list is a
/// zone of its own: in the private database for the person who started it ("Shared",
/// shared as a whole), in the shared database for those who joined. So there are two
/// engines: one for the private database, one for the shared one. Sharing itself (invite,
/// accept, stop, leave) is in CloudSync+Sharing.swift.
@MainActor
@Observable
final class CloudSync {
    enum Status: Equatable {
        case starting
        case syncing
        case upToDate(Date)
        case noAccount
        case problem(String)
    }

    static let containerID = SharedContainer.cloudContainerID

    private(set) var status: Status = .starting
    /// Who the shared list is with, by name: the others for its owner, the owner for those
    /// who joined. Empty while it's shared with no one (or there's none).
    var sharedWith: [String] = []
    /// The share, once looked up: for inviting more people.
    @ObservationIgnored var share: CKShare?

    var statusText: String {
        switch status {
        case .starting: String(localized: "Connecting…")
        case .syncing: String(localized: "Syncing…")
        case .upToDate(let date):
            String(localized: "Up to date · \(date.formatted(.relative(presentation: .named)))")
        case .noAccount: String(localized: "Sign in to iCloud to sync")
        case .problem(let message): message
        }
    }

    /// Settings' iCloud row: the sync's state, or that demo and test launches don't sync.
    static func statusText(of sync: CloudSync?) -> String {
        sync?.statusText ?? String(localized: "Off in demo mode")
    }

    @ObservationIgnored let store: FinitoStore
    @ObservationIgnored let container = CKContainer(identifier: CloudSync.containerID)
    @ObservationIgnored private let stateURL: URL
    @ObservationIgnored var state: PersistedState
    @ObservationIgnored private var engine: CKSyncEngine?
    @ObservationIgnored private var sharedEngine: CKSyncEngine?
    @ObservationIgnored let log = Logger(subsystem: "app.finito", category: "sync")

    struct PersistedState: Codable {
        var engine: CKSyncEngine.State.Serialization?
        /// The shared database's engine.
        var sharedEngine: CKSyncEngine.State.Serialization?
        /// CloudKit change tags etc. per record name, so saves don't conflict with ourselves.
        var systemFields: [String: Data] = [:]
        /// The zone of each record on the shared list, by record name: a deleted task is
        /// gone from the store by the time its delete is sent, and the delete needs its zone.
        var zones: [String: ListZone] = [:]
    }

    init(store: FinitoStore,
         stateURL: URL = FinitoPersistence.directory.appendingPathComponent(CloudEnvironment.current.stateFileName)) {
        self.store = store
        self.stateURL = stateURL
        if let data = try? Data(contentsOf: stateURL),
           let saved = try? JSONDecoder().decode(PersistedState.self, from: data) {
            state = saved
        } else {
            state = PersistedState()
        }
    }

    func start() {
        guard engine == nil else { return }
        let firstRun = state.engine == nil
        engine = CKSyncEngine(CKSyncEngine.Configuration(
            database: container.privateCloudDatabase, stateSerialization: state.engine, delegate: self))
        sharedEngine = CKSyncEngine(CKSyncEngine.Configuration(
            database: container.sharedCloudDatabase, stateSerialization: state.sharedEngine, delegate: self))
        store.onLocalChange = { [weak self] changes in self?.enqueue(changes) }
        log.notice("CloudKit environment: \(CloudEnvironment.current.rawValue, privacy: .public)")
        if firstRun, Self.syncedWithOtherEnvironment(stateURL: stateURL) {
            // The local records came from the other iCloud environment (an Xcode build, then a
            // release one, on the same device). Uploading them would copy test data into this
            // one, so drop them and take this environment's records instead.
            log.notice("First run after the other environment: dropping \(self.store.allRecordIDs.count) local records")
            store.applyRemote(saved: [], deleted: store.allRecordIDs)
        } else if firstRun {
            log.notice("First run: uploading \(self.store.allRecordIDs.count) local records")
            enqueueEverything()
        }
        Task {
            await refreshAccountStatus()
            await refreshShare()
        }
    }

    /// Whether this device has synced with the other CloudKit environment, so its local records
    /// belong there. The other environment's state file sits beside this one.
    static func syncedWithOtherEnvironment(stateURL: URL, current: CloudEnvironment = .current) -> Bool {
        let other: CloudEnvironment = current == .production ? .development : .production
        let otherURL = stateURL.deletingLastPathComponent().appendingPathComponent(other.stateFileName)
        return otherURL != stateURL && FileManager.default.fileExists(atPath: otherURL.path)
    }

    /// Pull the latest from iCloud (on launch, foreground, panel open, push).
    func fetchNow() async {
        guard let engine else { return }
        do {
            try await engine.fetchChanges()
            try await sharedEngine?.fetchChanges()
            log.notice("Fetch complete; \(self.store.tasks.count) open, \(self.store.filed.count) finished locally")
            if case .noAccount = status {} else { status = .upToDate(Date()) }
        } catch {
            log.error("Fetch failed: \(error.localizedDescription)")
        }
    }

    /// Push pending edits right away (e.g. when the app goes to the background).
    func sendNow() async {
        for engine in [engine, sharedEngine].compactMap({ $0 }) where !engine.state.pendingRecordZoneChanges.isEmpty {
            do { try await engine.sendChanges() } catch {
                log.error("Send failed: \(error.localizedDescription)")
            }
        }
    }

    // MARK: Local → iCloud

    private func enqueue(_ changes: [RecordChange]) {
        for change in changes {
            switch change {
            case .save(let id):
                let list = store.listZone(of: id)
                remember(id.uuidString, in: list)
                self.engine(for: list)?.state.add(pendingRecordZoneChanges: [.saveRecord(RecordMapper.recordID(id, in: list))])
            case .delete(let id):
                let list = store.listZone(of: id) ?? state.zones[id.uuidString]
                self.engine(for: list)?.state.add(pendingRecordZoneChanges: [.deleteRecord(RecordMapper.recordID(id, in: list))])
            }
        }
    }

    /// The private database's engine for the user's own zones (theirs and the list they
    /// started); the shared database's for a list they joined.
    private func engine(for list: ListZone?) -> CKSyncEngine? {
        guard let list, !list.isOwn else { return engine }
        return sharedEngine
    }

    private func remember(_ name: String, in list: ListZone?) {
        if let list { state.zones[name] = list } else { state.zones[name] = nil }
    }

    func enqueueEverything() {
        guard let engine else { return }
        var zones = [CKRecordZone(zoneID: RecordMapper.zoneID)]
        if store.sharedList?.isOwn == true { zones.append(CKRecordZone(zoneID: RecordMapper.zone(.ownShared))) }
        engine.state.add(pendingDatabaseChanges: zones.map { .saveZone($0) })
        enqueue(store.allRecordIDs.map { .save($0) })
    }

    private func buildRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard let id = UUID(uuidString: recordID.recordName) else { return nil }
        func base(_ type: String) -> CKRecord {
            if let data = state.systemFields[recordID.recordName],
               let cached = RecordMapper.decodeSystemFields(data), cached.recordType == type,
               cached.recordID.zoneID == recordID.zoneID {
                return cached
            }
            return CKRecord(recordType: type, recordID: recordID)
        }
        guard let item = store.syncedItem(id) else { return nil }
        let record = base(type(of: item).recordType)
        item.fill(record)
        return record
    }

    func persist() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private func refreshAccountStatus() async {
        do {
            let account = try await container.accountStatus()
            log.notice("iCloud account status: \(account.rawValue) (1 = available)")
            switch account {
            case .available:
                if status == .starting { status = .syncing }
                await fetchNow()
            case .noAccount, .restricted:
                status = .noAccount
            default:
                status = .problem("iCloud is temporarily unavailable.")
            }
        } catch {
            status = .problem(error.localizedDescription)
        }
    }

    /// Records arrived or went: the store hears of them, with the list each is on.
    private func apply(_ changes: CKSyncEngine.Event.FetchedRecordZoneChanges, from syncEngine: CKSyncEngine) {
        let pendingDeletes = Set(syncEngine.state.pendingRecordZoneChanges.compactMap { change -> String? in
            if case .deleteRecord(let id) = change { return id.recordName }
            return nil
        })
        var saved: [RemoteRecord] = []
        for modification in changes.modifications {
            let record = modification.record
            let name = record.recordID.recordName
            // The share record of a shared zone isn't an item.
            guard record.recordType != CKRecord.SystemType.share else { continue }
            let list = RecordMapper.list(of: record.recordID.zoneID)
            // Only the shared list this user is on; anything else is left alone.
            if let list, list != store.sharedList { continue }
            state.systemFields[name] = RecordMapper.encodeSystemFields(of: record)
            remember(name, in: list)
            // A local delete that hasn't been sent yet wins over an older remote edit.
            guard !pendingDeletes.contains(name), let parsed = RecordMapper.parse(record, list: list) else { continue }
            saved.append(parsed)
        }
        var deleted: [UUID] = []
        for deletion in changes.deletions {
            state.systemFields[deletion.recordID.recordName] = nil
            state.zones[deletion.recordID.recordName] = nil
            if let id = UUID(uuidString: deletion.recordID.recordName) { deleted.append(id) }
        }
        if !saved.isEmpty || !deleted.isEmpty {
            log.notice("Fetched \(saved.count) changed and \(deleted.count) deleted records")
        }
        store.applyRemote(saved: saved, deleted: deleted)
        persist()
    }
}

extension CloudSync: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        let isShared = syncEngine === sharedEngine
        switch event {
        case .stateUpdate(let update):
            if isShared { state.sharedEngine = update.stateSerialization } else { state.engine = update.stateSerialization }
            persist()

        case .accountChange(let change):
            // Both engines hear it; the private one speaks for the account.
            guard !isShared else { return }
            switch change.changeType {
            case .signIn:
                log.notice("iCloud account signed in")
                status = .syncing
                enqueueEverything()
            case .signOut, .switchAccounts:
                // Keep the user's tasks on this device; forget server bookkeeping. A list
                // shared by someone else belonged to that account.
                log.notice("iCloud account signed out or switched")
                state.systemFields = [:]
                state.zones = [:]
                if let list = store.sharedList, !list.isOwn { store.leaveSharedList() }
                persist()
                status = .noAccount
            @unknown default:
                break
            }

        case .fetchedDatabaseChanges(let changes):
            for deletion in changes.deletions {
                let zone = deletion.zoneID
                if !isShared, zone == RecordMapper.zoneID {
                    // Our zone was removed from iCloud (e.g. data reset). Re-upload what we have.
                    log.notice("Sync zone deleted on server; re-uploading")
                    state.systemFields = [:]
                    persist()
                    enqueueEverything()
                } else if let list = RecordMapper.list(of: zone), list == store.sharedList {
                    // The shared list was stopped (by its owner), or left on another device.
                    log.notice("Shared list zone gone; leaving it")
                    store.leaveSharedList()
                    sharedWith = []
                    share = nil
                }
            }

        case .fetchedRecordZoneChanges(let changes):
            apply(changes, from: syncEngine)

        case .sentRecordZoneChanges(let sent):
            for record in sent.savedRecords {
                state.systemFields[record.recordID.recordName] = RecordMapper.encodeSystemFields(of: record)
            }
            for id in sent.deletedRecordIDs {
                state.systemFields[id.recordName] = nil
                state.zones[id.recordName] = nil
            }
            var retry: [CKSyncEngine.PendingRecordZoneChange] = []
            for failure in sent.failedRecordSaves {
                let recordID = failure.record.recordID
                let name = recordID.recordName
                switch failure.error.code {
                case .serverRecordChanged:
                    // Someone else saved first. Adopt their version tag, then re-send ours (last writer wins).
                    if let server = failure.error.serverRecord {
                        state.systemFields[name] = RecordMapper.encodeSystemFields(of: server)
                    }
                    retry.append(.saveRecord(recordID))
                case .zoneNotFound where isShared:
                    // The list shared with us is gone: nothing to save it to.
                    state.systemFields[name] = nil
                case .zoneNotFound:
                    syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: recordID.zoneID))])
                    state.systemFields[name] = nil
                    retry.append(.saveRecord(recordID))
                case .unknownItem:
                    if state.systemFields[name] != nil, let id = UUID(uuidString: name) {
                        // It existed on the server and was deleted elsewhere (e.g. completed on another device).
                        state.systemFields[name] = nil
                        store.applyRemote(saved: [], deleted: [id])
                    } else {
                        retry.append(.saveRecord(recordID))
                    }
                case .networkFailure, .networkUnavailable, .zoneBusy, .serviceUnavailable,
                     .notAuthenticated, .operationCancelled, .requestRateLimited:
                    break // CKSyncEngine retries these on its own.
                default:
                    log.error("Save failed for \(name): \(failure.error.localizedDescription)")
                }
            }
            for (id, error) in sent.failedRecordDeletes {
                log.error("Delete failed for \(id.recordName): \(error.localizedDescription)")
            }
            if !retry.isEmpty { syncEngine.state.add(pendingRecordZoneChanges: retry) }
            if !sent.savedRecords.isEmpty || !sent.deletedRecordIDs.isEmpty {
                log.notice("Sent \(sent.savedRecords.count) saves and \(sent.deletedRecordIDs.count) deletes")
            }
            persist()
            status = .upToDate(Date())

        case .willFetchChanges, .willSendChanges:
            if case .upToDate = status { status = .syncing }
        case .didFetchChanges, .didSendChanges:
            if status == .syncing || status == .starting { status = .upToDate(Date()) }
        default:
            break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext,
                                   syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        var toSave: [CKRecord] = []
        var toDelete: [CKRecord.ID] = []
        var stale: [CKSyncEngine.PendingRecordZoneChange] = []
        for change in pending.prefix(300) {
            switch change {
            case .saveRecord(let id):
                if let record = buildRecord(for: id) { toSave.append(record) } else { stale.append(change) }
            case .deleteRecord(let id):
                toDelete.append(id)
            @unknown default:
                break
            }
        }
        // Items that no longer exist locally (e.g. added then completed before sending).
        if !stale.isEmpty { syncEngine.state.remove(pendingRecordZoneChanges: stale) }
        guard !toSave.isEmpty || !toDelete.isEmpty else { return nil }
        return CKSyncEngine.RecordZoneChangeBatch(recordsToSave: toSave, recordIDsToDelete: toDelete, atomicByZone: false)
    }
}
