import SwiftUI
import WidgetKit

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
    static let samples: [TaskItem] = [String(localized: "Call Mom"), String(localized: "Book a haircut"), String(localized: "Do laundry"), String(localized: "Reply to Anna about Saturday"),
                                      String(localized: "Return library books")].enumerated().map { index, title in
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
        #if os(iOS)
        FinitoUpNextWidget()
        UpNextLiveActivity()
        if #available(iOS 18.0, *) { QuickAddControl() }
        #endif
    }
}
