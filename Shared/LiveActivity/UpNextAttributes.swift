#if os(iOS)
import ActivityKit
import AppIntents
import Foundation

/// A running focus timer as a Live Activity, on the Lock Screen and in the Dynamic Island:
/// there only while the timer runs. Shared by the app, which starts and updates it, and the
/// widget extension, which draws it.
struct UpNextAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// The task being focused on; nil in activities from before, that ended on "all done".
        var taskID: UUID?
        var title: String
        /// How many other tasks are on today's list.
        var remaining: Int
        /// When the focus ends, while it runs.
        var focusEnd: Date? = nil
        /// What was left when it was paused.
        var pausedLeft: TimeInterval? = nil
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
