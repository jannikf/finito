import SwiftUI

/// The picker the repeat icon opens: when the task is for, and how it comes back. Changes
/// apply as they're picked; planning it for later takes it off today's list, so that closes
/// the sheet too.
struct RepeatSheet: View {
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
        ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                NotebookTitle(title: String(localized: "Plan"), size: 30)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.plain)
                    .font(Theme.text(16, .semibold))
                    .foregroundStyle(Theme.doneText)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("repeatDone")
            }
            if let title = store.task(taskID)?.title {
                Text(title)
                    .font(Theme.text(15, .medium))
                    .foregroundStyle(Theme.faded)
                    .lineLimit(2)
                    .padding(.top, 4)
            }
            if laterDays || (someday && !fromReminders) {
                heading("When")
                PlanPicker(plan: Binding(get: { nil }, set: { plan($0) }),
                           calendar: store.calendar, today: store.today, allowsSomeday: !fromReminders)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .sketchCard()
            }
            if estimates {
                heading("How long")
                EstimatePicker(minutes: Binding(get: { store.task(taskID)?.estimate },
                                                set: { store.setEstimate(taskID, minutes: $0) }))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sketchCard()
            }
            // A reminder repeats as Reminders says.
            if !fromReminders {
            heading("Repeat")
            RepeatPicker(rule: Binding(get: { store.repeatRule(for: taskID) },
                                       set: { store.setRepeat(taskID, to: $0) }),
                         calendar: store.calendar, today: store.today)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .sketchCard()
            }
            if store.canShare(taskID), sharedList || store.listZone(of: taskID) != nil {
                heading("Shared list")
                SharedListChoice(taskID: taskID, onMoved: { dismiss() })
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .sketchCard()
            }
            if StepsModel.isAvailable, suggestsSteps, !fromReminders, store.repeatRule(for: taskID) == nil, store.task(taskID) != nil {
                heading("Steps")
                StepsSuggester(taskID: taskID, onBrokenUp: { dismiss() })
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sketchCard()
            }
            if let task = store.task(taskID) ?? store.laterTask(taskID), ThingsBridge.canSend(task), ThingsBridge.isInstalled {
                heading("Things")
                Button {
                    dismiss()
                    ThingsBridge.send(taskID, in: store)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.system(size: 17))
                            .accessibilityHidden(true)
                        Text("Send to Things")
                            .font(Theme.text(16, .medium))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sketchCard()
                .accessibilityHint("Adds it to Things and moves it to Finito’s trash")
                .accessibilityIdentifier("sendToThings")
                Text("It goes to Things for the same day and leaves Finito; the trash keeps it for 30 days.")
                    .font(Theme.text(13))
                    .italic()
                    .foregroundStyle(Theme.faded)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                    .padding(.leading, 3)
            }
        }
        .padding(.horizontal, sketchInset)
        .padding(.top, 24)
        .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { SketchPaper().ignoresSafeArea() }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(Theme.text(14, .semibold))
            .textCase(.uppercase)
            .foregroundStyle(Theme.faded)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 18)
            .padding(.bottom, 6)
    }

    private func plan(_ plan: TaskPlan?) {
        guard let plan, let task = store.task(taskID) else { return }
        withAnimation(.snappy) { store.setPlan(taskID, to: plan) }
        guard store.task(taskID) == nil else { return }
        Announce.say(String(localized: "\(task.title) moved to \(plan.label(calendar: store.calendar, today: store.today))"))
        dismiss()
    }
}
