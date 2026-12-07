#if os(iOS)
import ActivityKit
import AppIntents
import Foundation

/// Up Next as a Live Activity, on the Lock Screen and in the Dynamic Island. Shared by the
/// app, which starts and updates it, and the widget extension, which draws it.
struct UpNextAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// The task up next; nil once the list is done, for the activity's last word.
        var taskID: UUID?
        var title: String
        /// How many follow it.
        var remaining: Int
    }
}

/// The activity's Finish button. A Live Activity's intent runs in the app, which files the
/// task as a tick in the list would.
struct FinishLiveTaskIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Finish Task"
    static let isDiscoverable = false

    @Parameter(title: "Task")
    var taskID: String

    init() {}

    init(taskID: UUID) {
        self.taskID = taskID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: taskID) { await LiveTaskFinisher.finish?(id) }
        return .result()
    }
}

/// Set by the app as it starts; the widget extension never runs the intent itself.
@MainActor
enum LiveTaskFinisher {
    static var finish: ((UUID) async -> Void)?
}
#endif
