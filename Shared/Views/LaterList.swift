import SwiftUI

/// The tasks that aren't for today: coming up, grouped by when (tomorrow, this week, next
/// week, later on), then the Someday shelf. Each can come to today's list, move to another
/// day, or go to the bin.
struct LaterList: View {
    @Environment(FinitoStore.self) private var store
    /// Something happened worth saying out loud, as the row it was on has gone.
    var onMoved: (String) -> Void = { _ in }
    /// Whether a task's Plan panel is open: the Mac's side panel stays while it is.
    var onChoosing: (Bool) -> Void = { _ in }
    /// The task whose Plan panel is open.
    @State private var choosingID: UUID?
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
        .onChange(of: choosingID) { _, id in onChoosing(id != nil) }
        .onDisappear { onChoosing(false) }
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

    /// The task, then when it's for (where the eye looks for a date), then ⋯, which opens
    /// its Plan panel.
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
            Button { choosingID = task.id } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.faded)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: choosing(task)) {
                LaterPlanPanel(task: task) { plan(task, $0) } onDelete: {
                    choosingID = nil
                    withAnimation(.snappy) { _ = store.delete(task.id) }
                }
            }
            .accessibilityLabel("More for \(task.title)")
            .accessibilityIdentifier("laterMore")
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(task.plan == .someday ? task.title : "\(task.title), \(when)")
        .accessibilityAction(named: Text("Do today")) { plan(task, nil) }
    }

    private func choosing(_ task: TaskItem) -> Binding<Bool> {
        Binding(get: { choosingID == task.id }, set: { if !$0, choosingID == task.id { choosingID = nil } })
    }

    private func plan(_ task: TaskItem, _ plan: TaskPlan?) {
        choosingID = nil
        guard plan != task.plan else { return }
        withAnimation(.snappy(duration: 0.3)) { store.setPlan(task.id, to: plan) }
        let when = plan?.label(calendar: store.calendar, today: store.today)
        onMoved(when.map { String(localized: "\(task.title) moved to \($0)") }
                ?? String(localized: "\(task.title) is on today’s list"))
    }
}

/// What ⋯ opens on a task in Later: when it's for, as in Plan on Today, and Delete. A sheet on
/// the iPhone, a popover on the Mac.
private struct LaterPlanPanel: View {
    let task: TaskItem
    let onPlan: (TaskPlan?) -> Void
    let onDelete: () -> Void
    @Environment(FinitoStore.self) private var store
    @State private var height: CGFloat = 420

    var body: some View {
        #if os(macOS)
        content
            .padding(18)
            .frame(width: 320)
            .background { SketchPaper() }
        #else
        ScrollView {
            content
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 12)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(minWidth: 320)
        .background { SketchPaper().ignoresSafeArea() }
        // As tall as its choices, taller while the calendar is open.
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        #endif
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            NotebookTitle(title: String(localized: "Plan"), size: 24)
            Text(task.title)
                .font(Theme.text(14, .medium))
                .foregroundStyle(Theme.faded)
                .lineLimit(2)
                .padding(.top, 4)
                .padding(.bottom, 10)
            PlanPicker(plan: Binding(get: { task.plan }, set: onPlan), calendar: store.calendar, today: store.today,
                       allowsSomeday: task.reminder == nil, offersAll: true)
            SketchRule(opacity: 0.5)
                .padding(.vertical, 4)
            Button(role: .destructive, action: onDelete) {
                HStack(spacing: 12) {
                    Image(systemName: "trash")
                        .font(.system(size: 15))
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    Text("Delete")
                        .font(Theme.text(17, .medium))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("laterDelete")
        }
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
