import Foundation

/// The open tasks as the widget sees them: the app's task file, less any ticked off in the
/// widget that the app hasn't filed yet. One ticked a moment ago stays a little while, its
/// circle filled, so the tap shows before the row goes.
struct WidgetTasks {
    var all: [TaskItem]
    /// Ticked but still on show.
    var ticked: Set<UUID> = []
    /// When the last of those goes.
    var nextChange: Date?

    /// How long a ticked task stays on show.
    static let hold: TimeInterval = 1.5

    var open: [TaskItem] { all.filter { !ticked.contains($0.id) } }

    static func load(at now: Date = Date()) -> WidgetTasks {
        let ticks = WidgetTicks.all()
        let showing = ticks.filter { now.timeIntervalSince($0.filedAt) < hold }
        let gone = Set(ticks.map(\.taskID)).subtracting(showing.map(\.taskID))
        let tasks = (FinitoPersistence.standard.load()?.tasks ?? [])
            .filter { !gone.contains($0.id) }
            .sorted { a, b in
                if a.sortKey != b.sortKey { return a.sortKey < b.sortKey }
                return a.createdAt < b.createdAt
            }
        return WidgetTasks(all: tasks, ticked: Set(showing.map(\.taskID)),
                           nextChange: showing.map { $0.filedAt.addingTimeInterval(hold) }.max())
    }
}
