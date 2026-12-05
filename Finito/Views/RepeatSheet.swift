import SwiftUI

/// The picker the repeat icon opens: how the task comes back. Changes apply as they're picked.
struct RepeatSheet: View {
    let taskID: UUID
    @Environment(FinitoStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                NotebookTitle(title: "Repeat", size: 30)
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
            RepeatPicker(rule: Binding(get: { store.repeatRule(for: taskID) },
                                       set: { store.setRepeat(taskID, to: $0) }),
                         calendar: store.calendar, today: store.today)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .sketchCard()
                .padding(.top, 18)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, sketchInset)
        .padding(.top, 24)
        .background { SketchPaper().ignoresSafeArea() }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
