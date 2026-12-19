import SwiftUI

/// The tasks that aren't for today: coming up, grouped by when (tomorrow, this week, next
/// week, later on), then the Someday shelf. Each can come to today's list, move to another
/// day, or go to the bin.
struct LaterList: View {
    @Environment(FinitoStore.self) private var store
    /// Something happened worth saying out loud, as the row it was on has gone.
    var onMoved: (String) -> Void = { _ in }
    /// A task moving to another group slides there rather than fading out and in.
    @Namespace private var rows

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if store.later.isEmpty {
                Text("Nothing planned for later. Plan a task from its repeat button, and it waits here until its day.")
                    .font(Theme.text(16, .medium))
                    .foregroundStyle(Theme.faded)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Coming up, by when.
            ForEach(LaterGroup.grouped(store.scheduled, calendar: store.calendar, today: store.today), id: \.group) { entry in
                section(entry.group.title, tasks: entry.tasks)
            }
            let someday = store.someday
            if !someday.isEmpty {
                section(String(localized: "Someday"), tasks: someday)
            }
        }
        .animation(.snappy(duration: 0.3), value: store.later.map(\.id))
        .animation(.snappy(duration: 0.3), value: store.later.map(\.plan))
    }

    private func section(_ title: String, tasks: [TaskItem]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.text(14, .semibold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.faded)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(tasks) { task in
                    row(task)
                        .matchedGeometryEffect(id: task.id, in: rows)
                    if task.id != tasks.last?.id { SketchRule(opacity: 0.5) }
                }
            }
            .padding(.horizontal, 14)
            .sketchCard()
        }
        .transition(.opacity)
    }

    /// The task, then when it's for (where the eye looks for a date), then its menu, which
    /// also brings it to today.
    private func row(_ task: TaskItem) -> some View {
        let when = task.plan?.label(calendar: store.calendar, today: store.today) ?? ""
        return HStack(spacing: 10) {
            Text(task.title)
                .font(Theme.text(17, .medium))
                .foregroundStyle(Theme.ink)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            if task.plan != .someday {
                Text(when)
                    .font(Theme.text(15, .medium))
                    .foregroundStyle(Theme.faded)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.opacity)
                    .accessibilityIdentifier("laterDate")
            }
            Menu {
                Button {
                    plan(task, nil)
                } label: {
                    Label("Do Today", systemImage: "arrow.up")
                }
                Divider()
                let tomorrowPlan = TaskPlan.on(tomorrow, calendar: store.calendar)
                let nextWeek = TaskPlan.nextWeek(calendar: store.calendar, today: store.today)
                if task.plan != tomorrowPlan { Button("Tomorrow") { plan(task, tomorrowPlan) } }
                if task.plan != nextWeek { Button("Next Week") { plan(task, nextWeek) } }
                if task.plan != .someday, task.reminder == nil { Button("Someday") { plan(task, .someday) } }
                Divider()
                Button("Delete", role: .destructive) {
                    withAnimation(.snappy) { _ = store.delete(task.id) }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.faded)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityLabel("More for \(task.title)")
            .accessibilityIdentifier("laterMore")
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(task.plan == .someday ? task.title : "\(task.title), \(when)")
        .accessibilityAction(named: Text("Do today")) { plan(task, nil) }
    }

    private var tomorrow: Date { store.calendar.date(byAdding: .day, value: 1, to: store.today) ?? store.today }

    private func plan(_ task: TaskItem, _ plan: TaskPlan?) {
        withAnimation(.snappy(duration: 0.3)) { store.setPlan(task.id, to: plan) }
        let when = plan?.label(calendar: store.calendar, today: store.today)
        onMoved(when.map { String(localized: "\(task.title) moved to \($0)") }
                ?? String(localized: "\(task.title) is on today’s list"))
    }
}

/// At the foot of Today while anything waits for later: "Later · 3", opening the list.
struct LaterLink: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text("Later · \(count)")
                    .font(Theme.text(15, .semibold))
                    .foregroundStyle(Theme.ink)
                SketchGlyph(kind: .right, size: 11, color: Theme.faded)
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .sketchCard(radius: 18, strength: 0.6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count == 1 ? "Later, 1 task" : "Later, \(count) tasks")
        .accessibilityHint("Tasks planned for another day or someday")
        .accessibilityIdentifier("laterLink")
    }
}
