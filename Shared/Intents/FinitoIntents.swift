import AppIntents
import Foundation

// Siri, Shortcuts and Spotlight: add a task, hear what's up next, and finish it, without
// opening Finito. The intents run in the app's own process (launched in the background if
// it isn't running), on the same store the lists show.

/// What the intents work on, registered once as the app starts.
@MainActor
final class IntentServices {
    let store: FinitoStore
    let sync: CloudSync?

    init(store: FinitoStore, sync: CloudSync?) {
        self.store = store
        self.sync = sync
    }

    /// Registers the store with App Intents. Call from the app's launch, before any intent runs.
    static func register(store: FinitoStore, sync: CloudSync?) {
        let services = IntentServices(store: store, sync: sync)
        AppDependencyManager.shared.add(dependency: services)
    }

    /// A finished task and the one now up next, if any.
    struct Finished {
        let task: TaskItem
        let next: TaskItem?
    }

    /// Adds a task at the end of today's list.
    func add(_ title: String) async throws -> TaskItem {
        freshen()
        guard let task = store.add(title) else { throw FinitoIntentError.emptyTitle }
        await saveAndSend()
        return task
    }

    /// The task up next, and how many follow it; nil when today's list is empty.
    func upNext() -> (task: TaskItem, more: Int)? {
        freshen()
        guard let first = store.tasks.first else { return nil }
        return (first, store.tasks.count - 1)
    }

    /// Files the task up next; nil when there's nothing to finish.
    func finishUpNext() async -> Finished? {
        freshen()
        guard let first = store.tasks.first else { return nil }
        return await finish(first)
    }

    /// Files the given open task.
    func complete(_ id: UUID) async throws -> Finished {
        freshen()
        guard let task = store.task(id) else { throw FinitoIntentError.taskGone }
        return await finish(task)
    }

    func entity(_ task: TaskItem) -> TaskEntity {
        TaskEntity(task, isUpNext: store.tasks.first?.id == task.id)
    }

    private func finish(_ task: TaskItem) async -> Finished {
        store.file(task.id)
        await saveAndSend()
        return Finished(task: task, next: store.tasks.first)
    }

    /// Picks up anything ticked in the widget or due today, so the intent sees the list the
    /// user would.
    private func freshen() {
        store.refreshDay()
    }

    /// Writes the change to disk and hands it to iCloud now: a background launch can be
    /// suspended as soon as the intent returns.
    private func saveAndSend() async {
        FinitoPersistence.flush()
        await sync?.sendNow()
    }
}

// MARK: - Task entity

/// An open task on Today, as Siri and Shortcuts see it.
struct TaskEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Task"
    static let defaultQuery = TaskQuery()

    let id: UUID
    @Property(title: "Title")
    var title: String
    @Property(title: "Up Next")
    var isUpNext: Bool

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }

    init(_ task: TaskItem, isUpNext: Bool) {
        id = task.id
        title = task.title
        self.isUpNext = isUpNext
    }
}

struct TaskQuery: EntityStringQuery {
    @Dependency private var services: IntentServices

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [TaskEntity] {
        let store = services.store
        return identifiers.compactMap { store.task($0) }.map { services.entity($0) }
    }

    @MainActor
    func entities(matching string: String) async throws -> [TaskEntity] {
        let store = services.store
        return store.tasks.filter { $0.title.localizedStandardContains(string) }
            .map { services.entity($0) }
    }

    /// Today's list, in order, for the Shortcuts picker.
    @MainActor
    func suggestedEntities() async throws -> [TaskEntity] {
        let store = services.store
        return store.tasks.map { services.entity($0) }
    }
}

// MARK: - Errors

enum FinitoIntentError: Error, CustomLocalizedStringResourceConvertible {
    case emptyTitle
    case taskGone

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .emptyTitle: "A task needs a few words."
        case .taskGone: "That task isn’t on today’s list any more."
        }
    }
}

// MARK: - Intents

/// Adds a task to the end of today's list.
struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Task"
    static let description = IntentDescription("Adds a task to the end of today’s list in Finito.")

    @Parameter(title: "Task", requestValueDialog: "What do you need to do?")
    var title: String

    @Dependency private var services: IntentServices

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$title) to Finito")
    }

    init() {}

    init(title: String) {
        self.title = title
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<TaskEntity> & ProvidesDialog {
        let task = try await services.add(title)
        let entity = services.entity(task)
        let dialog: IntentDialog = entity.isUpNext
            ? "Added “\(task.title)”. It’s up next."
            : "Added “\(task.title)” to today’s list."
        return .result(value: entity, dialog: dialog)
    }
}

/// Says which task is up next: the first one on today's list.
struct UpNextIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Up Next"
    static let description = IntentDescription("Tells you the task at the top of today’s list in Finito.")

    @Dependency private var services: IntentServices

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<TaskEntity?> & ProvidesDialog {
        guard let (first, more) = services.upNext() else {
            return .result(value: nil, dialog: "Nothing on today’s list. Bravissimo!")
        }
        let dialog: IntentDialog = switch more {
        case 0: "Up next: “\(first.title)”. It’s the last one today."
        case 1: "Up next: “\(first.title)”, and one more after it."
        default: "Up next: “\(first.title)”, and \(more) more after it."
        }
        return .result(value: services.entity(first), dialog: dialog)
    }
}

/// Marks the task that's up next as done, and says what's next.
struct FinishUpNextIntent: AppIntent {
    static let title: LocalizedStringResource = "Finish Up Next"
    static let description = IntentDescription("Marks the task at the top of today’s list in Finito as done.")

    @Dependency private var services: IntentServices

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let finished = await services.finishUpNext() else {
            return .result(dialog: "Nothing left to finish today. Bravissimo!")
        }
        return .result(dialog: FinishedDialog.after(finished))
    }
}

/// Marks any open task as done, for Shortcuts.
struct CompleteTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete Task"
    static let description = IntentDescription("Marks a task on today’s list in Finito as done.")

    @Parameter(title: "Task")
    var task: TaskEntity

    @Dependency private var services: IntentServices

    static var parameterSummary: some ParameterSummary {
        Summary("Complete \(\.$task)")
    }

    init() {}

    init(task: TaskEntity) {
        self.task = task
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let finished = try await services.complete(task.id)
        return .result(dialog: FinishedDialog.after(finished))
    }
}

private enum FinishedDialog {
    @MainActor
    static func after(_ finished: IntentServices.Finished) -> IntentDialog {
        guard let next = finished.next else {
            return "Finished “\(finished.task.title)”. That was the last one. Finito!"
        }
        return "Finished “\(finished.task.title)”. Up next: “\(next.title)”."
    }
}

// MARK: - App Shortcuts

/// The phrases Siri knows without setup, also shown in Spotlight and the Shortcuts app.
struct FinitoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Add a task to \(.applicationName)",
                "Add to \(.applicationName)",
                "New \(.applicationName) task",
            ],
            shortTitle: "Add Task",
            systemImageName: "plus.circle"
        )
        #if os(iOS)
        AppShortcut(
            intent: QuickAddIntent(),
            phrases: [
                "Quick add in \(.applicationName)",
                "Open \(.applicationName) to add a task",
            ],
            shortTitle: "Quick Add",
            systemImageName: "square.and.pencil"
        )
        #endif
        AppShortcut(
            intent: UpNextIntent(),
            phrases: [
                "What’s up next in \(.applicationName)",
                "What’s next in \(.applicationName)",
                "\(.applicationName) up next",
            ],
            shortTitle: "Up Next",
            systemImageName: "list.bullet"
        )
        AppShortcut(
            intent: FinishUpNextIntent(),
            phrases: [
                "Finish up next in \(.applicationName)",
                "Mark up next as done in \(.applicationName)",
                "I finished my \(.applicationName) task",
            ],
            shortTitle: "Finish Up Next",
            systemImageName: "checkmark.circle"
        )
    }

    static let shortcutTileColor: ShortcutTileColor = .red
}
