import AppIntents
import SwiftUI
import WidgetKit

/// Today's open tasks on Finito's paper, each with a circle that ticks it off. Tapping
/// anywhere else opens the app.
struct TasksWidgetView: View {
    let entry: TasksEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins

    private var isSmall: Bool { family == .systemSmall }
    /// Rows that fit under the heading; when there are more, the last one says how many.
    private var capacity: Int { family == .systemLarge ? 10 : 4 }
    private var shown: [TaskItem] {
        entry.tasks.count > capacity ? Array(entry.tasks.prefix(capacity - 1)) : entry.tasks
    }
    private var hidden: Int { entry.tasks.count - shown.count }

    var body: some View {
        list
        .animation(.easeInOut(duration: 0.5), value: entry.tasks.map(\.id))
        // Set out past the margins, to stand in the widget's own corner.
        .overlay(alignment: .bottomTrailing) {
            gazza
                .offset(x: margins.trailing, y: margins.bottom)
                .allowsHitTesting(false)
        }
        .containerBackground(for: .widget) { Theme.paper }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading
            if entry.tasks.isEmpty {
                allDone
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, task in
                        row(task, isFirst: index == 0, ruled: index < shown.count - 1 || hidden > 0)
                            // A ticked row fades away; the rest close up.
                            .transition(.asymmetric(insertion: .opacity,
                                                    removal: .opacity.combined(with: .scale(scale: 0.96, anchor: .leading))))
                    }
                    if hidden > 0 {
                        Text("+\(hidden) more")
                            .font(Theme.text(isSmall ? 12 : 13, .medium))
                            .foregroundStyle(Theme.faded)
                            .padding(.leading, checkWidth + 8)
                            .padding(.top, 5)
                    }
                }
                .padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Gazza

    /// Gazza in the bottom corner, cheering once it's all done.
    @ViewBuilder
    private var gazza: some View {
        if entry.tasks.isEmpty {
            Image("GazzaCleared")
                .resizable()
                .scaledToFit()
                .frame(width: clearedWidth)
                .offset(x: -8, y: -6)
                .accessibilityHidden(true)
        }
    }

    private var clearedWidth: CGFloat {
        switch family {
        case .systemSmall: 92
        case .systemLarge: 200
        default: 150
        }
    }

    private var rowHeight: CGFloat { family == .systemLarge ? 30 : 26 }
    private var heading: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Today")
                    .font(Theme.text(isSmall ? 17 : 19, .bold))
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                // The red pencil line under the heading, as in the app.
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: isSmall ? 40 : 46, height: 2.5)
                    .rotationEffect(.degrees(-1.2))
            }
            Spacer(minLength: 4)
            if entry.openCount > 0 {
                Text("\(entry.openCount)")
                    .contentTransition(.numericText(countsDown: true))
                    .font(Theme.text(isSmall ? 13 : 14, .semibold))
                    .foregroundStyle(Theme.faded)
                    .accessibilityLabel("\(entry.openCount) open")
            }
        }
    }

    private var checkWidth: CGFloat { isSmall ? 18 : 20 }

    private func row(_ task: TaskItem, isFirst: Bool, ruled: Bool) -> some View {
        let ticked = entry.ticked.contains(task.id)
        return HStack(spacing: 8) {
            Button(intent: TickTaskIntent(taskID: task.id)) {
                // The app's own circle; ticked, the finished one pops in over it.
                ZStack {
                    SketchCheck(size: checkWidth)
                    if ticked {
                        SketchCheck(size: checkWidth, done: true)
                            .transition(.scale(scale: 0.3).combined(with: .opacity))
                    }
                }
                .scaleEffect(ticked ? 1.08 : 1)
                .animation(.spring(duration: 0.4, bounce: 0.55), value: ticked)
                .frame(width: checkWidth, height: checkWidth)
                    // A larger target than the circle itself.
                    .frame(width: checkWidth + 8, height: rowHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, -4)
            .padding(.trailing, -4)
            .accessibilityLabel(ticked ? "\(task.title), done" : "Tick off \(task.title)")
            // The button already says the title.
            Text(task.title)
                .accessibilityHidden(true)
                .font(Theme.text(isSmall ? 13 : 14, isFirst ? .semibold : .medium))
                .strikethrough(ticked, color: Theme.ink.opacity(0.65))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay(alignment: .bottom) {
            if ruled {
                Rectangle()
                    .fill(Theme.rule.opacity(0.7))
                    .frame(height: 0.75)
                    .padding(.leading, checkWidth + 8)
            }
        }
    }

    private var allDone: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Finito!")
                .font(Theme.hand(isSmall ? 30 : 34))
                .foregroundStyle(Theme.ink)
            Text("Nothing left on today’s list.")
                .font(Theme.text(isSmall ? 12 : 13, .medium))
                .foregroundStyle(Theme.faded)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, isSmall ? 4 : 10)
        .padding(.trailing, isSmall ? 0 : clearedWidth)
    }
}
