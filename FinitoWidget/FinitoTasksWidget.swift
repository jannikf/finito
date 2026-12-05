import SwiftUI
import WidgetKit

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

struct TasksEntry: TimelineEntry {
    let date: Date
    let tasks: [TaskItem]
    var ticked: Set<UUID> = []

    init(date: Date, tasks: [TaskItem], ticked: Set<UUID> = []) {
        self.date = date
        self.tasks = tasks
        self.ticked = ticked
    }

    init(date: Date, _ loaded: WidgetTasks) {
        self.init(date: date, tasks: loaded.all, ticked: loaded.ticked)
    }

    var openCount: Int { tasks.count - ticked.count }
}

/// Redrawn when the app saves (it asks for that) and after every tick. Just after a tick
/// there are two entries: the tapped circle filled, then the row gone.
struct TasksProvider: TimelineProvider {
    func placeholder(in context: Context) -> TasksEntry {
        TasksEntry(date: Date(), tasks: Self.samples)
    }

    func getSnapshot(in context: Context, completion: @escaping (TasksEntry) -> Void) {
        let loaded = WidgetTasks.load()
        completion(context.isPreview && loaded.all.isEmpty
                   ? TasksEntry(date: Date(), tasks: Self.samples) : TasksEntry(date: Date(), loaded))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TasksEntry>) -> Void) {
        let now = Date()
        let loaded = WidgetTasks.load(at: now)
        var entries = [TasksEntry(date: now, loaded)]
        if let next = loaded.nextChange {
            entries.append(TasksEntry(date: next, WidgetTasks.load(at: next)))
        }
        completion(Timeline(entries: entries, policy: .never))
    }

/// For the widget gallery, before there are tasks of your own.
    static let samples: [TaskItem] = ["Call Mom", "Book a haircut", "Do laundry", "Reply to Anna about Saturday",
                                      "Return library books"].enumerated().map { index, title in
        TaskItem(title: String(localized: String.LocalizationValue(title)), createdAt: .distantPast, sortKey: Double(index))
    }
}

struct FinitoTasksWidget: Widget {
    nonisolated static let kind = "FinitoTasks"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: TasksProvider()) { entry in
            TasksWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Your open tasks. Tick one off right here.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct FinitoWidgetBundle: WidgetBundle {
    var body: some Widget {
        FinitoTasksWidget()
    }
}
