import SwiftUI

/// The Mac's plan and repeat choices, opened from a task's menu: when the task is for, and
/// how it comes back. Changes apply as they're picked, as on iPhone.
struct MacRepeatPopover: View {
    let taskID: UUID
    @Environment(FinitoStore.self) private var store
    @AppStorage(Feature.laterDays.key) private var laterDays = false
    @AppStorage(Feature.someday.key) private var someday = false
    /// Steps are offered only once turned on in Settings → Advanced.
    @AppStorage(SettingsKey.suggestSteps) private var suggestsSteps = false
    @AppStorage(Feature.estimates.key) private var estimates = true
    @AppStorage(Feature.sharedList.key) private var sharedList = true
    @Environment(\.dismiss) private var dismiss

    private var fromReminders: Bool { (store.task(taskID) ?? store.laterTask(taskID))?.reminder != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NotebookTitle(title: String(localized: "Plan"), size: 24)
            if let title = store.task(taskID)?.title {
                Text(title)
                    .font(Theme.text(13, .medium))
                    .foregroundStyle(Theme.faded)
                    .lineLimit(2)
                    .padding(.top, 2)
            }
            if laterDays || (someday && !fromReminders) {
                heading("When")
                PlanPicker(plan: Binding(get: { nil }, set: { plan in
                               if let plan { withAnimation(.snappy) { store.setPlan(taskID, to: plan) } }
                           }),
                           calendar: store.calendar, today: store.today, allowsSomeday: !fromReminders)
            }
            if estimates {
                heading("How long")
                EstimatePicker(minutes: Binding(get: { store.task(taskID)?.estimate },
                                                set: { store.setEstimate(taskID, minutes: $0) }))
                    .padding(.top, 6)
            }
            // A reminder repeats as Reminders says.
            if !fromReminders {
            heading("Repeat")
            RepeatPicker(rule: Binding(get: { store.repeatRule(for: taskID) },
                                       set: { store.setRepeat(taskID, to: $0) }),
                         calendar: store.calendar, today: store.today)
            }
            if store.canShare(taskID), sharedList || store.listZone(of: taskID) != nil {
                heading("Shared list")
                SharedListChoice(taskID: taskID, compact: true, onMoved: { dismiss() })
                    .padding(.top, 4)
            }
            if StepsModel.isAvailable, suggestsSteps, !fromReminders, store.repeatRule(for: taskID) == nil, store.task(taskID) != nil {
                heading("Steps")
                StepsSuggester(taskID: taskID, onBrokenUp: { dismiss() }, compact: true)
                    .padding(.top, 6)
            }
        }
        .padding(18)
        .frame(width: 340)
        .background { SketchPaper() }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(Theme.text(12, .semibold))
            .textCase(.uppercase)
            .foregroundStyle(Theme.faded)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 12)
    }
}
