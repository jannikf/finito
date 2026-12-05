import ServiceManagement
import SwiftUI

/// A page pushed over Today inside the panel, with its own back header. Laid out after the
/// Mac sketches: a 28 pt margin, a heavy title over a pencil rule, paper cards.
struct MacSubpage: View {
    let route: PanelModel.Route
    @Environment(PanelModel.self) private var model
    @Environment(FinitoStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            SketchNavHeader(title: title, subtitle: subtitle, back: goBack, inset: MacPage.inset, inlineTitle: title == "Settings")
                .padding(.top, 24)
                .background {
                    // ⌘[ goes back, like the chevron.
                    Button("Back", action: goBack)
                        .keyboardShortcut("[", modifiers: .command)
                        .opacity(0)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

            Group {
                switch route {
                case .completedTasks: CompletedTasksPage()
                case .deletedTasks: DeletedTasksContent(compact: true)
                case .allDays: AllDaysPage()
                case .day(let date): DayPage(date: date)
                case .settings: MacSettingsPage()
                }
            }
            .fadesUnderHeader()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func goBack() {
        switch route {
        case .day: model.route = model.dayFromAllDays ? .allDays : .completedTasks
        case .allDays: model.route = .completedTasks
        case .completedTasks, .deletedTasks, .settings: model.route = nil
        }
    }

    private var title: String {
        switch route {
        case .completedTasks: "Completed"
        case .deletedTasks: "Deleted tasks"
        case .allDays: "All days"
        case .day(let date): date.formatted(.dateTime.weekday(.wide))
        case .settings: "Settings"
        }
    }

    private var subtitle: String? {
        switch route {
        case .allDays: nil
        case .day(let date): store.archiveDay(date).map { "\(date.formatted(.dateTime.day().month(.wide))) · \($0.items.count) completed" }
        case .completedTasks, .deletedTasks, .settings: nil
        }
    }
}

/// Measurements shared by the pages.
private enum MacPage {
    static let inset: CGFloat = 28
}

// MARK: - Completed tasks

/// Completed tasks: the day so far on a card, what's finished and what's still open, and
/// earlier days underneath.
private struct CompletedTasksPage: View {
    @Environment(FinitoStore.self) private var store
    @Environment(PanelModel.self) private var model

    var body: some View {
        let items = store.filedToday
        ScrollView {
            if items.isEmpty && store.tasks.isEmpty && store.earlierDays.isEmpty {
                CompletedEmptyState(compact: true)
                    .padding(.horizontal, MacPage.inset)
                    .padding(.bottom, 90)
                    .containerRelativeFrame(.vertical)
            } else {
            VStack(alignment: .leading, spacing: 0) {
                CompletedOverview(count: items.count, compact: true)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Finished")
                            .font(Theme.text(19, .bold))
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        ArchivedList(items: items.reversed())
                    }
                    .padding(14)
                    .notebookCard(tilted: false)
                }
                if !store.tasks.isEmpty {
                    SketchSectionLabel(title: "Still open · \(store.tasks.count)")
                        .padding(.top, 24)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(store.tasks.enumerated()), id: \.element.id) { index, task in
                            OpenTaskRow(title: task.title, showsRule: index < store.tasks.count - 1)
                        }
                    }
                    .padding(.top, 12)
                }
                if !store.earlierDays.isEmpty {
                    EarlierSection(days: store.earlierDays, today: store.today, calendar: store.calendar, compact: true,
                                   openDay: { day in
                                       model.dayFromAllDays = false
                                       model.route = .day(day.day)
                                   },
                                   openAllDays: { model.route = .allDays })
                        .padding(.top, 30)
                }
            }
            .padding(.horizontal, MacPage.inset)
            .padding(.bottom, 28)
            }
        }
        .scrollIndicators(.never)
    }
}

/// A task still on today's list: an empty circle and its title, over a pencil rule.
private struct OpenTaskRow: View {
    let title: String
    let showsRule: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 15) {
                SketchCheck(size: 16)
                Text(title)
                    .font(Theme.text(15))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 4)
            .padding(.vertical, 8)
            .frame(minHeight: 28)
            SketchRule(opacity: showsRule ? 0.47 : 0)
                .padding(.leading, 35)
                .padding(.top, 5)
        }
        .frame(minHeight: 40, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), still open")
    }
}

/// Finished tasks, newest first, ruled like the sketch's archive rows.
private struct ArchivedList: View {
    let items: [FiledItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                ArchivedTaskRow(title: item.title, time: item.filedAt)
                    .padding(.leading, 5)
                    .padding(.bottom, 2)
            }
        }
    }
}

// MARK: - All days

/// Every earlier day, grouped by month.
private struct AllDaysPage: View {
    @Environment(FinitoStore.self) private var store
    @Environment(PanelModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                HistoryList(days: store.earlierDays, calendar: store.calendar, rowHeight: 40) { day in
                    model.dayFromAllDays = true
                    model.route = .day(day.day)
                }
                ReferenceGazza(asset: "GazzaArchive").frame(height: 110)
            }
            .padding(.horizontal, MacPage.inset)
            .padding(.top, 24)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.never)
    }
}

// MARK: - Past day

private struct DayPage: View {
    let date: Date
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let day = store.archiveDay(date) {
                    ArchiveSpot(compact: true)
                    ArchivedList(items: day.items.reversed())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .notebookCard(tilted: false)
                        .overGazza()
                }
            }
            .padding(.horizontal, MacPage.inset)
            .padding(.bottom, 28)
        }
        .scrollIndicators(.never)
    }
}

// MARK: - Settings

private struct MacSettingsPage: View {
    @AppStorage(SettingsKey.sound) private var soundOn = true
    @AppStorage(SettingsKey.edgeDelay) private var edgeDelay = 0.35
    @AppStorage(SettingsKey.autoUpdate) private var autoUpdate = true
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(SettingsKey.panelSide) private var panelSide = PanelSide.right.rawValue
    @Environment(PanelModel.self) private var model
    @Environment(CloudSync.self) private var sync: CloudSync?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        @Bindable var model = model

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SettingsSection("Panel") {
                    ChoiceRow(title: "Side", options: PanelSide.allCases.map { ($0.rawValue, $0.title) },
                              selection: $panelSide)
                    SettingsRule()
                    SliderRow(title: "Reveal delay", value: $edgeDelay, range: 0.1...1.5, step: 0.05,
                              detail: edgeDelay.formatted(.number.precision(.fractionLength(2))) + " s")
                        .accessibilityLabel("Reveal delay")
                    SettingsRule()
                    ToggleRow(title: "Keep panel open", isOn: $model.pinned, height: 41)
                    SettingsRule()
                    ToggleRow(title: "Open at login", isOn: $launchAtLogin, height: 45)
                        .onChange(of: launchAtLogin) { _, on in
                            do {
                                if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                            } catch {
                                launchAtLogin = SMAppService.mainApp.status == .enabled
                            }
                        }
                }

                SettingsSection("Appearance") {
                    AppearancePicker(selection: $appearance)
                        .onChange(of: appearance) { _, _ in AppAppearance.current.apply() }
                }

                SettingsSection("When all tasks are completed") {
                    ToggleRow(title: "Sound", isOn: $soundOn, height: 52)
                    if soundOn {
                        FinishSoundPicker(rowHeight: 32)
                            .padding(.horizontal, -6)
                            .padding(.bottom, 10)
                    }
                }

                SettingsSection("Sync") {
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("iCloud")
                                .font(Theme.text(16.5, .medium))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 12)
                            Text(sync?.statusText ?? "Off in demo mode")
                                .font(Theme.text(13.5))
                                .foregroundStyle(Theme.faded)
                                .multilineTextAlignment(.trailing)
                                .lineLimit(2)
                        }
                        Text("Sync tasks and history with your iPhone.")
                            .font(Theme.text(13))
                            .foregroundStyle(Theme.faded)
                    }
                    .padding(.top, 13)
                    .padding(.bottom, 16)
                }

                #if DIRECT_DISTRIBUTION
                SettingsSection("Updates") {
                    ToggleRow(title: "Check automatically", isOn: $autoUpdate, height: 53)
                    SettingsRule()
                    Button { Updater.shared.check(userInitiated: true) } label: {
                        HStack(spacing: 0) {
                            Text("Check for Updates…")
                                .font(Theme.text(16.5, .medium))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 8)
                            Text("Version \(Updater.shared.currentVersion)")
                                .font(Theme.text(13.5))
                                .foregroundStyle(Theme.faded)
                                .padding(.trailing, 6)
                            SketchGlyph(kind: .right, size: 14)
                        }
                        .frame(height: 51)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                #endif

                Button("Quit Finito") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .font(Theme.text(15, .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.leading, 3)
                    .padding(.top, 2)
            }
            .padding(.horizontal, MacPage.inset)
            .padding(.top, 28)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.never)
    }
}

/// A bold faded label over a paper card, as in the sketch's settings.
private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            SketchSectionLabel(title: title)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sketchCard(radius: 13)
        }
        .padding(.bottom, 21)
    }
}

private struct SettingsRule: View {
    var body: some View { SketchRule(opacity: 0.75) }
}

private struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    var height: CGFloat = 44

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(title)
                .font(Theme.text(16.5, .medium))
                .foregroundStyle(Theme.ink)
        }
        .toggleStyle(SketchToggleStyle())
        .padding(.leading, 1)
        .frame(height: height)
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let detail: String
    var top: CGFloat = 24
    var bottom: CGFloat = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(Theme.text(16.5, .medium))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 8)
                Text(detail)
                    .font(Theme.text(13.5))
                    .foregroundStyle(Theme.faded)
                    .monospacedDigit()
            }
            .padding(.leading, 1)
            SketchSlider(value: $value, range: range, step: step)
                .padding(.leading, 2)
                .padding(.trailing, 3)
        }
        .padding(.top, top)
        .padding(.bottom, bottom)
    }
}

/// A title with a few pencilled choices beside it, the chosen one highlighted.
private struct ChoiceRow: View {
    let title: String
    let options: [(value: String, title: String)]
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(Theme.text(16, .medium))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                ForEach(options, id: \.value) { option in
                    let chosen = selection == option.value
                    Button { selection = option.value } label: {
                        Text(option.title)
                            .font(Theme.text(15, chosen ? .semibold : .medium))
                            .foregroundStyle(chosen ? Theme.ink : Theme.faded)
                            .frame(width: 64, height: 30)
                            .background {
                                if chosen {
                                    SketchShape(radius: 9).fill(Theme.highlight)
                                        .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: 0.6) }
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
        }
        .frame(minHeight: 45)
        .animation(.snappy(duration: 0.2), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// System, Light or Dark: three pencilled choices, the chosen one highlighted.
private struct AppearancePicker: View {
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppAppearance.allCases) { option in
                let chosen = selection == option.rawValue
                Button { selection = option.rawValue } label: {
                    Text(option.title)
                        .font(Theme.text(15, chosen ? .semibold : .medium))
                        .foregroundStyle(chosen ? Theme.ink : Theme.faded)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if chosen {
                                SketchShape(radius: 9).fill(Theme.highlight)
                                    .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: 0.6) }
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, -6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Appearance")
    }
}
