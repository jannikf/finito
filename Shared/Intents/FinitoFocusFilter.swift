import AppIntents
import Foundation

// Focus filters: while a Focus is on (Work, say), Today can leave out Apple Reminders, or show
// only some reminder lists. Finito's own tasks always stay. Settings' choice of lists is left as
// it is, and comes back when the Focus ends.

/// A Reminders list, to pick in a Focus filter.
struct ReminderListEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Reminders List"
    static let defaultQuery = ReminderListQuery()

    let id: String
    @Property(title: "Name")
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

struct ReminderListQuery: EntityQuery {
    @Dependency private var services: IntentServices

    @MainActor
    func entities(for identifiers: [String]) async throws -> [ReminderListEntity] {
        let wanted = Set(identifiers)
        return all().filter { wanted.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [ReminderListEntity] {
        all()
    }

    @MainActor
    private func all() -> [ReminderListEntity] {
        (services.reminders?.lists ?? []).map { ReminderListEntity(id: $0.id, name: $0.title) }
    }
}

struct FinitoFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Set Finito Filter"
    static let description = IntentDescription("Choose which Apple Reminders show on Today during this Focus.")

    @Parameter(title: "Show Apple Reminders", default: true)
    var showsReminders: Bool

    /// Empty: the lists picked in Finito's Settings.
    @Parameter(title: "Only These Lists")
    var lists: [ReminderListEntity]?

    @Dependency private var services: IntentServices

    static var parameterSummary: some ParameterSummary {
        When(\.$showsReminders, .equalTo, true) {
            Summary {
                \.$showsReminders
                \.$lists
            }
        } otherwise: {
            Summary {
                \.$showsReminders
            }
        }
    }

    var displayRepresentation: DisplayRepresentation {
        guard showsReminders else { return DisplayRepresentation(title: "No Apple Reminders") }
        guard let lists, !lists.isEmpty else { return DisplayRepresentation(title: "All of Finito") }
        let names = lists.map(\.name).formatted(.list(type: .and))
        return DisplayRepresentation(title: "Reminders from \(names)")
    }

    /// The limit this filter sets; the system runs it with its defaults as the Focus ends, which
    /// comes out as no limit at all.
    var limit: ReminderBridge.FocusLimit {
        ReminderBridge.FocusLimit(showsReminders: showsReminders,
                                  listIDs: showsReminders ? lists.flatMap { $0.isEmpty ? nil : Set($0.map(\.id)) } : nil)
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await services.reminders?.setFocus(limit)
        return .result()
    }
}
