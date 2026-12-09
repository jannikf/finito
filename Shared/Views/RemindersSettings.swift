import SwiftUI

/// The Apple Reminders card in Settings, on both platforms: the switch, and once it's on, the
/// lists to bring in. Each platform wraps it in its own section and card.
struct RemindersSettingsRows: View {
    let bridge: ReminderBridge
    var rowHeight: CGFloat = 52
    var listRowHeight: CGFloat = 44
    /// iOS puts an icon before the switch's title.
    var icon: String? = nil
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A closure, not `set: switched`: Xcode 26's compiler crashes turning the method into
            // the binding's setter.
            Toggle(isOn: Binding(get: { bridge.isOn || asking }, set: { on in switched(on) })) {
                HStack(spacing: 13) {
                    if let icon { Image(systemName: icon).font(.system(size: 19, weight: .regular)).frame(width: 23).accessibilityHidden(true) }
                    Text("Show reminders").font(Theme.text(16.5, .medium))
                }
                .foregroundStyle(Theme.ink)
            }
            .toggleStyle(SketchToggleStyle())
            .padding(.vertical, 6)
            .frame(minHeight: rowHeight)
            .accessibilityIdentifier("remindersToggle")
            if bridge.isOn {
                ForEach(bridge.lists) { list in
                    SketchRule(opacity: 0.6).padding(.trailing, 1)
                    listRow(list)
                }
                if !bridge.saveLists.isEmpty {
                    SketchRule(opacity: 0.6).padding(.trailing, 1)
                    saveRow
                }
            }
        }
    }

    /// Where tasks typed in Finito go: nowhere else, or to one of the lists shown.
    private var saveRow: some View {
        let current = bridge.saveLists.first { $0.id == bridge.saveListID }
        return HStack(spacing: 8) {
            Text("New tasks go to")
                .font(Theme.text(15.5, .medium))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            Menu {
                Button { bridge.setSaveList(nil) } label: {
                    if current == nil { Label("Finito only", systemImage: "checkmark") } else { Text("Finito only") }
                }
                ForEach(bridge.saveLists) { list in
                    Button { bridge.setSaveList(list.id) } label: {
                        if current?.id == list.id { Label(list.title, systemImage: "checkmark") } else { Text(verbatim: list.title) }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    if let current { Circle().fill(current.color).frame(width: 8, height: 8) }
                    Text(current.map { $0.title } ?? String(localized: "Finito only"))
                        .font(Theme.text(15))
                        .foregroundStyle(Theme.faded)
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.faded)
                }
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityIdentifier("remindersSaveList")
        }
        .padding(.vertical, 6)
        .frame(minHeight: listRowHeight)
        .accessibilityElement(children: .contain)
    }

    private func listRow(_ list: ReminderList) -> some View {
        let shown = bridge.selectedListIDs.contains(list.id)
        return Button { bridge.setList(list.id, shown: !shown) } label: {
            HStack(spacing: 11) {
                Circle().fill(list.color).frame(width: 9, height: 9)
                    .padding(.leading, 4)
                Text(verbatim: list.title)
                    .font(Theme.text(15.5))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 8)
                if shown { SketchGlyph(kind: .check, size: 17, color: Theme.accent) }
            }
            .padding(.vertical, 6)
            .frame(minHeight: listRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: list.title))
        .accessibilityAddTraits(shown ? .isSelected : [])
    }

    private func switched(_ on: Bool) {
        guard on else { bridge.turnOff(); return }
        asking = true
        Task {
            await bridge.turnOn()
            asking = false
        }
    }
}

/// The words under the Reminders card: what it does, or, when Finito may not see Reminders,
/// where to allow it.
struct RemindersFootnote: View {
    let bridge: ReminderBridge
    var size: CGFloat = 13
    @Environment(\.openURL) private var openURL

    var body: some View {
        if bridge.access == .denied {
            VStack(alignment: .leading, spacing: 6) {
                Text("Finito isn’t allowed to see your reminders. Allow it under Privacy & Security → Reminders.")
                Button("Open Settings") { openURL(Self.settingsURL) }
                    .buttonStyle(.plain)
                    .font(Theme.text(size + 1, .semibold))
                    .foregroundStyle(Theme.accent)
                    .italic(false)
                    .accessibilityIdentifier("openRemindersSettings")
            }
            .modifier(Note(size: size))
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("Reminders due today, overdue or without a date appear on Today; one moved to a later day waits on Later. Ticking one off completes it in Reminders and planning one moves its date; deleting one here leaves the reminder alone.")
                if bridge.isOn, bridge.saveListID != nil {
                    Text("Tasks you add in Finito become reminders in that list too.")
                }
            }
            .modifier(Note(size: size))
        }
    }

    private static var settingsURL: URL {
        #if os(macOS)
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders")!
        #else
        URL(string: UIApplication.openSettingsURLString)!
        #endif
    }

    private struct Note: ViewModifier {
        let size: CGFloat
        func body(content: Content) -> some View {
            content
                .font(Theme.text(size))
                .italic()
                .foregroundStyle(Theme.faded)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 3)
        }
    }
}
