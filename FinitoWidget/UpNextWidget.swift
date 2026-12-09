#if os(iOS)
import AppIntents
import SwiftUI
import WidgetKit

/// Up Next on the Lock Screen: the task at the top of today's list, and how many follow.
struct FinitoUpNextWidget: Widget {
    nonisolated static let kind = "FinitoUpNext"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: TasksProvider()) { entry in
            UpNextAccessoryView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Up Next")
        .description("The task at the top of today’s list.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct UpNextAccessoryView: View {
    let entry: TasksEntry
    @Environment(\.widgetFamily) private var family

    private var open: [TaskItem] { entry.tasks.filter { !entry.ticked.contains($0.id) } }
    private var first: TaskItem? { open.first }

    var body: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryCircular: circular
        default: rectangular
        }
    }

    private var inline: some View {
        Group {
            if let first {
                Label(first.title, systemImage: "circle")
            } else {
                Label("All done today", systemImage: "checkmark.circle")
            }
        }
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if open.isEmpty {
                Image(systemName: "checkmark")
                    .font(.system(size: 22, weight: .semibold))
            } else {
                VStack(spacing: -2) {
                    Text("\(open.count)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6)
                    Text("to do")
                        .font(.system(size: 9, weight: .medium))
                        .textCase(.uppercase)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(open.isEmpty ? Text("All done today") : Text("\(open.count) tasks to do"))
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Up Next")
                .font(.system(size: 12, weight: .semibold))
                .textCase(.uppercase)
                .widgetAccentable()
            if let first {
                Text(first.title)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
                if open.count > 1 {
                    Text(open.count == 2 ? "1 more after it" : "\(open.count - 1) more after it")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("All done today")
                    .font(.system(size: 15, weight: .semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Quick Add in Control Center, on the Lock Screen's controls and on the Action button:
/// opens Finito with a new task ready to type.
@available(iOS 18.0, *)
struct QuickAddControl: ControlWidget {
    nonisolated static let kind = "app.finito.Finito.quickAdd"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: QuickAddIntent()) {
                Label("Add Task", systemImage: "square.and.pencil")
            }
        }
        .displayName("Add to Finito")
        .description("Opens Finito with a new task ready to type.")
    }
}
#endif
