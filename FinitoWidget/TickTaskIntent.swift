import AppIntents
import CloudKit
import Foundation

/// Ticks a task off from the widget. The tick is left for the app to file (the app is the
/// only one writing the task file) and sent to iCloud right away, so another device doesn't
/// keep showing the task open until this phone's app is next opened.
struct TickTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Tick Off Task"
    static let isDiscoverable = false

    @Parameter(title: "Task")
    var taskID: String

    init() {}

    init(taskID: UUID) {
        self.taskID = taskID.uuidString
    }

    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: taskID),
              let task = WidgetTasks.load().open.first(where: { $0.id == id }) else { return .result() }
        let tick = WidgetTick(taskID: id, filedID: UUID(), title: task.title,
                              createdAt: task.createdAt, filedAt: Date())
        WidgetTicks.save(tick)
        // The widget is only redrawn once this returns, so iCloud isn't waited for here: the
        // tick shows at once and the send goes on alongside. If it doesn't get through, the
        // tick stays unsent and the app sends it instead.
        Task.detached {
            if await Self.send(tick) { WidgetTicks.markSent(tick.taskID) }
            WidgetTicks.announce()
        }
        return .result()
    }

    /// Files the task in iCloud: its completed record saved, the task record deleted. False if
    /// iCloud couldn't be reached in time; the app sends it later then.
    private static func send(_ tick: WidgetTick) async -> Bool {
        #if DIRECT_DISTRIBUTION
        // The Developer ID build's widget has no iCloud of its own: the app sends it.
        return false
        #else
        let filed = tick.filed
        let record = CKRecord(recordType: FiledItem.recordType, recordID: RecordMapper.recordID(filed.id))
        filed.fill(record)
        let taskRecord = RecordMapper.recordID(tick.taskID)
        let config = CKOperation.Configuration()
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        let database = CKContainer(identifier: SharedContainer.cloudContainerID).privateCloudDatabase
        do {
            let (saves, deletes) = try await database.configuredWith(configuration: config) { db in
                try await db.modifyRecords(saving: [record], deleting: [taskRecord],
                                           savePolicy: .allKeys, atomically: false)
            }
            let saved = (try? saves[record.recordID]?.get()) != nil
            let deleted: Bool
            switch deletes[taskRecord] {
            case .success: deleted = true
            case .failure(let error as CKError) where error.code == .unknownItem: deleted = true
            default: deleted = false
            }
            return saved && deleted
        } catch {
            return false
        }
        #endif
    }
}
