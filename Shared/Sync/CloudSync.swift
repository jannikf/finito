import CloudKit
import Foundation
import Observation
import os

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

/// Keeps the store in step with the user's private iCloud database using CKSyncEngine.
/// Each task and each completed task is its own record, so edits on different devices merge.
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

    static let containerID = "iCloud.app.finito.Finito"

    private(set) var status: Status = .starting

    var statusText: String {
        switch status {
        case .starting: "Connecting…"
        case .syncing: "Syncing…"
        case .upToDate(let date):
            "Up to date · " + date.formatted(.relative(presentation: .named))
        case .noAccount: "Sign in to iCloud to sync"
        case .problem(let message): message
        }
    }

    @ObservationIgnored private let store: FinitoStore
    @ObservationIgnored private let stateURL: URL
    @ObservationIgnored private var state: PersistedState
    @ObservationIgnored private var engine: CKSyncEngine?
    @ObservationIgnored private let log = Logger(subsystem: "app.finito", category: "sync")

    private struct PersistedState: Codable {
        var engine: CKSyncEngine.State.Serialization?
        /// CloudKit change tags etc. per record name, so saves don't conflict with ourselves.
        var systemFields: [String: Data] = [:]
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
        let container = CKContainer(identifier: Self.containerID)
        let firstRun = state.engine == nil
        let config = CKSyncEngine.Configuration(
            database: container.privateCloudDatabase,
            stateSerialization: state.engine,
            delegate: self
        )
        let engine = CKSyncEngine(config)
        self.engine = engine
        store.onLocalChange = { [weak self] changes in self?.enqueue(changes) }
        log.notice("CloudKit environment: \(CloudEnvironment.current.rawValue, privacy: .public)")
        if firstRun {
            log.notice("First run: uploading \(self.store.allRecordIDs.count) local records")
            enqueueEverything()
        }
        Task { await refreshAccountStatus(container) }
    }

    /// Pull the latest from iCloud (on launch, foreground, panel open, push).
    func fetchNow() async {
        guard let engine else { return }
        do {
            try await engine.fetchChanges()
            log.notice("Fetch complete; \(self.store.tasks.count) open, \(self.store.filed.count) finished locally")
            if case .noAccount = status {} else { status = .upToDate(Date()) }
        } catch {
            log.error("Fetch failed: \(error.localizedDescription)")
        }
    }

    /// Push pending edits right away (e.g. when the app goes to the background).
    func sendNow() async {
        guard let engine, !engine.state.pendingRecordZoneChanges.isEmpty else { return }
        do { try await engine.sendChanges() } catch {
            log.error("Send failed: \(error.localizedDescription)")
        }
    }

    // MARK: Local → iCloud

    private func enqueue(_ changes: [RecordChange]) {
        guard let engine else { return }
        engine.state.add(pendingRecordZoneChanges: changes.map {
            switch $0 {
            case .save(let id): .saveRecord(RecordMapper.recordID(id))
            case .delete(let id): .deleteRecord(RecordMapper.recordID(id))
            }
        })
    }

    private func enqueueEverything() {
        guard let engine else { return }
        engine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: RecordMapper.zoneID))])
        engine.state.add(pendingRecordZoneChanges: store.allRecordIDs.map { .saveRecord(RecordMapper.recordID($0)) })
    }

    private func buildRecord(for recordID: CKRecord.ID) -> CKRecord? {
        guard let id = UUID(uuidString: recordID.recordName) else { return nil }
        func base(_ type: String) -> CKRecord {
            if let data = state.systemFields[recordID.recordName],
               let cached = RecordMapper.decodeSystemFields(data), cached.recordType == type {
                return cached
            }
            return CKRecord(recordType: type, recordID: recordID)
        }
        if let task = store.task(id) {
            let record = base(RecordMapper.taskType)
            RecordMapper.fill(record, with: task)
            return record
        }
        if let item = store.filedItem(id) {
            let record = base(RecordMapper.filedType)
            RecordMapper.fill(record, with: item)
            return record
        }
        if let item = store.trashedItem(id) {
            let record = base(RecordMapper.trashedType)
            RecordMapper.fill(record, with: item)
            return record
        }
        return nil
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private func refreshAccountStatus(_ container: CKContainer) async {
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
}

extension CloudSync: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        switch event {
        case .stateUpdate(let update):
            state.engine = update.stateSerialization
            persist()

        case .accountChange(let change):
            switch change.changeType {
            case .signIn:
                log.notice("iCloud account signed in")
                status = .syncing
                enqueueEverything()
            case .signOut, .switchAccounts:
                // Keep the user's tasks on this device; forget server bookkeeping.
                log.notice("iCloud account signed out or switched")
                state.systemFields = [:]
                persist()
                status = .noAccount
            @unknown default:
                break
            }

        case .fetchedDatabaseChanges(let changes):
            if changes.deletions.contains(where: { $0.zoneID == RecordMapper.zoneID }) {
                // Our zone was removed from iCloud (e.g. data reset). Re-upload what we have.
                log.notice("Sync zone deleted on server; re-uploading")
                state.systemFields = [:]
                persist()
                enqueueEverything()
            }

        case .fetchedRecordZoneChanges(let changes):
            let pendingDeletes = Set(syncEngine.state.pendingRecordZoneChanges.compactMap { change -> String? in
                if case .deleteRecord(let id) = change { return id.recordName }
                return nil
            })
            var saved: [RemoteRecord] = []
            for modification in changes.modifications {
                let record = modification.record
                state.systemFields[record.recordID.recordName] = RecordMapper.encodeSystemFields(of: record)
                // A local delete that hasn't been sent yet wins over an older remote edit.
                guard !pendingDeletes.contains(record.recordID.recordName),
                      let parsed = RecordMapper.parse(record) else { continue }
                saved.append(parsed)
            }
            var deleted: [UUID] = []
            for deletion in changes.deletions {
                state.systemFields[deletion.recordID.recordName] = nil
                if let id = UUID(uuidString: deletion.recordID.recordName) { deleted.append(id) }
            }
            if !saved.isEmpty || !deleted.isEmpty {
                log.notice("Fetched \(saved.count) changed and \(deleted.count) deleted records")
            }
            store.applyRemote(saved: saved, deleted: deleted)
            persist()

        case .sentRecordZoneChanges(let sent):
            for record in sent.savedRecords {
                state.systemFields[record.recordID.recordName] = RecordMapper.encodeSystemFields(of: record)
            }
            for id in sent.deletedRecordIDs {
                state.systemFields[id.recordName] = nil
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
                case .zoneNotFound:
                    syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: RecordMapper.zoneID))])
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
