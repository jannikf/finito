import SwiftUI
import WidgetKit

/// Up Next on the watch face: the task at the top of today's list, and how many follow. Read
/// from the watch app's task file, which it keeps in step with iCloud and reloads us after.
struct UpNextEntry: TimelineEntry {
    let date: Date
    let first: String?
    let open: Int
}

struct UpNextProvider: TimelineProvider {
    func placeholder(in context: Context) -> UpNextEntry {
        UpNextEntry(date: Date(), first: String(localized: "Call Mom"), open: 3)
    }

    func getSnapshot(in context: Context, completion: @escaping (UpNextEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : Self.now())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UpNextEntry>) -> Void) {
        // The app reloads us as the list changes; the next midnight starts a new day too.
        let midnight = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
        completion(Timeline(entries: [Self.now()], policy: .after(midnight)))
    }

    static func now() -> UpNextEntry {
        let tasks = (FinitoPersistence.standard.load()?.tasks ?? []).sorted { a, b in
            a.sortKey != b.sortKey ? a.sortKey < b.sortKey : a.createdAt < b.createdAt
        }
        return UpNextEntry(date: Date(), first: tasks.first?.title, open: tasks.count)
    }
}

@main
struct FinitoWatchWidgets: WidgetBundle {
    var body: some Widget {
        UpNextComplication()
    }
}

struct UpNextComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FinitoWatchUpNext", provider: UpNextProvider()) { entry in
            UpNextComplicationView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Up Next")
        .description("The task at the top of today’s list.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline, .accessoryCorner])
    }
}

struct UpNextComplicationView: View {
    let entry: UpNextEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            if let first = entry.first {
                Label(first, systemImage: "circle")
            } else {
                Label("All done today", systemImage: "checkmark.circle")
            }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if entry.open == 0 {
                    Image(systemName: "checkmark").font(.system(size: 20, weight: .semibold))
                } else {
                    VStack(spacing: -2) {
                        Text("\(entry.open)")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.6)
                        Text("to do").font(.system(size: 9, weight: .medium)).textCase(.uppercase)
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.open == 0 ? Text("All done today") : Text("\(entry.open) tasks to do"))
        case .accessoryCorner:
            Image(systemName: entry.open == 0 ? "checkmark.circle" : "circle")
                .font(.system(size: 20, weight: .semibold))
                .widgetLabel {
                    Text(entry.first ?? String(localized: "All done"))
                }
        default:
            VStack(alignment: .leading, spacing: 1) {
                Text("Up Next")
                    .font(.system(size: 12, weight: .semibold))
                    .textCase(.uppercase)
                    .widgetAccentable()
                Text(entry.first ?? String(localized: "All done today"))
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
                if entry.open > 1 {
                    Text(entry.open == 2 ? "1 more after it" : "\(entry.open - 1) more after it")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}
