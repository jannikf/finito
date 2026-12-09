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

/// In the notebook's hand, as far as a watch face allows: the pencilled circle that turns
/// into a sun, a strip of red tape on Up Next, Avenir Next and Gazza's handwriting. Faces that
/// tint their complications keep the shapes and take the accent on the tape and the sun.
struct UpNextComplicationView: View {
    let entry: UpNextEntry
    @Environment(\.widgetFamily) private var family

    private var allDone: Bool { entry.open == 0 }

    var body: some View {
        switch family {
        case .accessoryInline:
            // One line of system text: no drawing or fonts of our own here.
            if let first = entry.first {
                Label("Up Next: \(first)", systemImage: "circle")
            } else {
                Label("All done. Bravissimo!", systemImage: "sun.max")
            }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if allDone {
                    sun(size: 26)
                } else {
                    PencilStroke(shape: Circle(), color: .white, opacity: 0.9, width: 1.4)
                        .padding(5)
                    VStack(spacing: -3) {
                        Text("\(entry.open)")
                            .font(Theme.text(19, .heavy))
                            .minimumScaleFactor(0.6)
                        Text("to do")
                            .font(Theme.hand(12))
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(allDone ? Text("All done today") : Text("\(entry.open) tasks to do"))
        case .accessoryCorner:
            Group {
                if allDone { sun(size: 22) } else { SketchSun(size: 26, rays: 0) }
            }
            .widgetLabel {
                Text(entry.first ?? String(localized: "All done"))
            }
        default:
            HStack(alignment: .center, spacing: 7) {
                if allDone { sun(size: 20) } else { SketchSun(size: 20, rays: 0) }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 5) {
                        Pigment(shape: SketchShape(radius: 1, wobble: 1.2), color: Theme.pomodoro)
                            .frame(width: 18, height: 7)
                            .rotationEffect(.degrees(-7))
                            .widgetAccentable()
                        Text(allDone ? "All done" : "Up Next")
                            .font(Theme.text(12, .medium).italic())
                            .foregroundStyle(.secondary)
                    }
                    Text(entry.first ?? String(localized: "Bravissimo!"))
                        .font(entry.first == nil ? Theme.hand(20) : Theme.text(15, .semibold))
                        .lineLimit(2)
                    if entry.open > 1 {
                        Text(entry.open == 2 ? "1 more after it" : "\(entry.open - 1) more after it")
                            .font(Theme.hand(14))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    /// A finished day: the circle filled with butter, rays out.
    private func sun(size: CGFloat) -> some View {
        ZStack {
            Circle().fill(Theme.butter).frame(width: size, height: size)
            SketchSun(size: size, rays: 1)
        }
        .widgetAccentable()
    }
}
