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
            Toggle(isOn: Binding(get: { bridge.isOn || asking }, set: switched)) {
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
            }
        }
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
            Text("Reminders due today, overdue or without a date appear on Today. Ticking one off completes it in Reminders; deleting one here leaves the reminder alone.")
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
