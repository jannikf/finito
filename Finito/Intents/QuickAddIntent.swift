import AppIntents
import Observation

/// Opens Finito ready to type a task, as the + does: for the Action button, Control Center
/// and the Lock Screen, where a spoken "What do you need to do?" is slower than the keyboard.
struct QuickAddIntent: AppIntent {
    static let title: LocalizedStringResource = "Quick Add"
    static let description = IntentDescription("Opens Finito with a new task ready to type.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        QuickAddRequest.shared.ask()
        return .result()
    }
}

/// A quick add asked for from outside the app. Today starts a new task when it sees one,
/// including one asked for before it appeared (the app was launched by the intent).
@MainActor
@Observable
final class QuickAddRequest {
    static let shared = QuickAddRequest()

    /// Goes up with each request, so Today can react to a second one too.
    private(set) var number = 0
    private(set) var pending = false

    func ask() {
        number += 1
        pending = true
    }

    /// True once per request: Today takes it and starts the task.
    func take() -> Bool {
        defer { pending = false }
        return pending
    }
}
