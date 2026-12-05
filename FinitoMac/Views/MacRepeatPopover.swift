import SwiftUI

/// The Mac's repeat choice, opened from a task's menu: how the task comes back.
/// Changes apply as they're picked, as on iPhone.
struct MacRepeatPopover: View {
    let taskID: UUID
    @Environment(FinitoStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NotebookTitle(title: "Repeat", size: 24)
            if let title = store.task(taskID)?.title {
                Text(title)
                    .font(Theme.text(13, .medium))
                    .foregroundStyle(Theme.faded)
                    .lineLimit(2)
                    .padding(.top, 2)
            }
            RepeatPicker(rule: Binding(get: { store.repeatRule(for: taskID) },
                                       set: { store.setRepeat(taskID, to: $0) }),
                         calendar: store.calendar, today: store.today)
                .padding(.top, 12)
        }
        .padding(18)
        .frame(width: 300)
        .background { SketchPaper() }
    }
}
