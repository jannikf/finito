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
            SketchNavHeader(title: title, subtitle: subtitle, back: goBack, inset: MacPage.inset, inlineTitle: title == String(localized: "Settings"),
                            showsTitle: !titleScrolls)
                .padding(.top, 24)
                // With the title scrolling, the header ends a fade's height under the back row.
                .padding(.bottom, titleScrolls ? HeaderFade.underWordmark - 6 : 0)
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
                case .allDays: AllDaysPage()
                case .day(let date): DayPage(date: date)
                case .season(let year): SeasonContent(year: year, metrics: .mac(inset: MacPage.inset))
                case .settings: MacSettingsPage()
                case .advanced: MacAdvancedPage()
                case .later: MacLaterPage()
                case .focus: EmptyView()  // PanelRootView shows the timer on its own
                }
            }
            .fadesUnderHeader(height: titleScrolls ? HeaderFade.underWordmark : HeaderFade.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Completed sets its title in its own content, beside Gazza, as on the iPhone and the Duo.
    private var titleScrolls: Bool { route == .completedTasks }

    private func goBack() {
        switch route {
        case .day: model.route = model.dayFromAllDays ? .allDays : .completedTasks
        case .allDays: model.route = .completedTasks
        case .season: model.route = .allDays
        case .advanced: model.route = .settings
        case .completedTasks, .settings, .later, .focus: model.route = nil
        }
    }

    private var title: String {
        switch route {
        case .completedTasks: String(localized: "Completed")
        case .allDays: String(localized: "All days")
        case .day(let date): date.formatted(.dateTime.weekday(.wide))
        case .season: String(localized: "La Stagione")
        case .settings: String(localized: "Settings")
        case .advanced: String(localized: "Advanced")
        case .later: String(localized: "Later")
        case .focus: String(localized: "Focus")
        }
    }

    private var subtitle: String? {
        switch route {
        case .allDays, .season: nil
        case .day(let date): store.archiveDay(date)?.subtitle
        case .completedTasks, .settings, .advanced, .later, .focus: nil
        }
    }
}

/// Measurements shared by the pages.
private enum MacPage {
    static let inset: CGFloat = 28
}

// MARK: - Completed

private struct CompletedTasksPage: View {
    @Environment(PanelModel.self) private var model

    var body: some View {
        CompletedContent(metrics: .mac(inset: MacPage.inset),
                         onOpenDay: { day in
                             model.dayFromAllDays = false
                             model.route = .day(day.day)
                         },
                         onOpenAllDays: { model.route = .allDays },
                         scrollingTitle: String(localized: "Completed"))
    }
}

private struct AllDaysPage: View {
    @Environment(PanelModel.self) private var model

    var body: some View {
        AllDaysContent(metrics: .mac(inset: MacPage.inset), onOpenDay: { day in
            model.dayFromAllDays = true
            model.route = .day(day.day)
        }, onOpenSeason: { model.route = .season($0) })
    }
}

private struct DayPage: View {
    let date: Date
    @Environment(FinitoStore.self) private var store

    var body: some View {
        if let day = store.archiveDay(date) {
            DayContent(day: day, metrics: .mac(inset: MacPage.inset))
        }
    }
}

// MARK: - Later

private struct MacLaterPage: View {
    var body: some View {
        ScrollView {
            LaterList()
                .padding(.horizontal, MacPage.inset)
                .padding(.top, 16)
                .padding(.bottom, 28)
        }
        .scrollIndicators(.never)
    }
}

// MARK: - Settings

private struct MacSettingsPage: View {
    @AppStorage(SettingsKey.sound) private var soundOn = true
    @AppStorage(SettingsKey.edgeDelay) private var edgeDelay = 0.35
    @AppStorage(SettingsKey.holdDuration) private var holdDuration = HoldCheck.defaultHold
    @AppStorage(SettingsKey.autoUpdate) private var autoUpdate = true
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(SettingsKey.panelSide) private var panelSide = PanelSide.right.rawValue
    @AppStorage(SettingsKey.quickCaptureShortcut) private var captureShortcut = QuickCaptureShortcut.fallback.rawValue
    @AppStorage(Feature.sharedList.key) private var sharedListOn = true
    @Environment(PanelModel.self) private var model
    @Environment(FinitoStore.self) private var store
    @Environment(CloudSync.self) private var sync: CloudSync?
    @Environment(ReminderBridge.self) private var reminders: ReminderBridge?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var importResult: TaskImport.Result?
    @AppStorage(SettingsKey.understandPhrases) private var understandsPhrases = true

    var body: some View {
        @Bindable var model = model

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SettingsSection(String(localized: "Panel")) {
                    HStack(spacing: 12) {
                        Text("Side")
                            .font(Theme.text(16, .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        PencilChoice(options: PanelSide.allCases.map { .init(value: $0.rawValue, title: Text(verbatim: $0.title)) },
                                     selection: $panelSide, height: 30, optionWidth: 64)
                    }
                    .frame(minHeight: 45)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Side")
                    SettingsRule()
                    SliderRow(title: String(localized: "Reveal delay"), value: $edgeDelay, range: 0.1...1.5, step: 0.05,
                              detail: edgeDelay.formatted(.number.precision(.fractionLength(2))) + " s")
                        .accessibilityLabel("Reveal delay")
                    SettingsRule()
                    ToggleRow(title: String(localized: "Keep panel open"), isOn: $model.pinned, height: 41)
                    SettingsRule()
                    ToggleRow(title: String(localized: "Open at login"), isOn: $launchAtLogin, height: 45)
                        .onChange(of: launchAtLogin) { _, on in
                            do {
                                if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                            } catch {
                                launchAtLogin = SMAppService.mainApp.status == .enabled
                            }
                        }
                }

                SettingsSection(String(localized: "Quick add")) {
                    HStack(spacing: 12) {
                        Text("Shortcut")
                            .font(Theme.text(16, .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        PencilChoice(options: QuickCaptureShortcut.allCases.map {
                                         .init(value: $0.rawValue, title: Text(verbatim: $0.title).accessibilityLabel($0.spokenTitle))
                                     },
                                     selection: $captureShortcut, height: 30, optionWidth: 78,
                                     identifierPrefix: "quickCaptureShortcut")
                    }
                    .frame(minHeight: 45)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Quick add shortcut")
                    Text("Add a task from any app, without opening the panel.")
                        .font(Theme.text(12.5))
                        .italic()
                        .foregroundStyle(Theme.faded)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 10)
                }

                SettingsSection(String(localized: "Completing a task")) {
                    SliderRow(title: String(localized: "Hold for"), value: $holdDuration, range: 0...HoldCheck.longestHold, step: 0.05,
                              detail: HoldCheck.holdLabel(holdDuration), top: 14, bottom: 4)
                        .accessibilityLabel("Hold to complete")
                    Text("How long you press a task’s circle to finish it. All the way left, a click does it.")
                        .font(Theme.text(12.5))
                        .italic()
                        .foregroundStyle(Theme.faded)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 10)
                }

                SettingsSection(String(localized: "Appearance")) {
                    PencilChoice.appearance($appearance, height: 32, outline: 0.6)
                        .padding(.vertical, 10)
                        .padding(.horizontal, -6)
                        .onChange(of: appearance) { _, _ in AppAppearance.current.apply() }
                }

                SettingsSection(String(localized: "When all tasks are completed")) {
                    ToggleRow(title: String(localized: "Sound"), isOn: $soundOn, height: 52)
                    if soundOn {
                        FinishSoundPicker(rowHeight: 32)
                            .padding(.horizontal, -6)
                            .padding(.bottom, 10)
                    }
                }

                if let reminders {
                    VStack(alignment: .leading, spacing: 0) {
                        SettingsSection(String(localized: "Apple Reminders"), bottom: 7) {
                            RemindersSettingsRows(bridge: reminders, rowHeight: 50, listRowHeight: 36)
                        }
                        RemindersFootnote(bridge: reminders, size: 12.5)
                            .padding(.bottom, 21)
                    }
                    .onAppear { reminders.recheckAccess() }
                }

                SettingsSection(String(localized: "Sync")) {
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("iCloud")
                                .font(Theme.text(16.5, .medium))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 12)
                            Text(CloudSync.statusText(of: sync))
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

                if sharedListOn || store.sharedList != nil {
                    SettingsSection(String(localized: "Shared list")) {
                        SharedListControls(sync: sync, compact: true)
                            .padding(.vertical, 10)
                    }
                }

                Button { model.route = .advanced } label: {
                    HStack(spacing: 0) {
                        Text("Advanced")
                            .font(Theme.text(16.5, .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        SketchGlyph(kind: .right, size: 14)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 51)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sketchCard(radius: 13)
                .padding(.bottom, 12)
                .accessibilityIdentifier("advancedRow")

                Button(action: chooseFile) {
                    HStack(spacing: 0) {
                        Text("Import tasks…")
                            .font(Theme.text(16.5, .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 51)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sketchCard(radius: 13)
                .padding(.bottom, 21)
                .accessibilityIdentifier("importRow")

                #if DIRECT_DISTRIBUTION
                SettingsSection(String(localized: "Updates")) {
                    ToggleRow(title: String(localized: "Check automatically"), isOn: $autoUpdate, height: 53)
                    SettingsRule()
                    Button { Updater.shared.check(userInitiated: true) } label: {
                        HStack(spacing: 0) {
                            Text(String(localized: "Check for Updates…"))
                                .font(Theme.text(16.5, .medium))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 8)
                            Text(String(localized: "Version \(Updater.shared.currentVersion)"))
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
        .overlay {
            if let importResult {
                ZStack {
                    Color.black.opacity(0.18)
                        .accessibilityHidden(true)
                    ImportReview(result: importResult) {
                        closeImport()
                    } add: { undated in
                        store.importTasks(importResult.items, undated: undated)
                        closeImport()
                        model.route = nil
                    }
                    .padding(.horizontal, 22)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.18), value: importResult)
    }

    /// The open panel takes the focus; the Finito panel stays put behind it, and until the
    /// review is answered.
    private func chooseFile() {
        model.choosingFile = true
        let open = NSOpenPanel()
        open.allowedContentTypes = TaskImport.fileTypes
        open.allowsMultipleSelection = false
        open.canChooseDirectories = false
        open.message = String(localized: "Choose a Todoist backup, a CSV file or a list of tasks.")
        open.prompt = String(localized: "Import")
        NSApp.activate()
        open.begin { response in
            MainActor.assumeIsolated {
                guard response == .OK, let url = open.url else { model.choosingFile = false; return }
                let data = (try? Data(contentsOf: url)) ?? Data()
                importResult = TaskImport.read(data, fileName: url.lastPathComponent, understands: understandsPhrases,
                                               today: store.now(), calendar: store.calendar)
            }
        }
    }

    private func closeImport() {
        importResult = nil
        model.choosingFile = false
    }
}

// MARK: - Advanced

/// Settings → Advanced: Finito's newer parts, each to turn on or off. Off hides the part;
/// nothing made with it is lost.
private struct MacAdvancedPage: View {
    @AppStorage(Feature.laterDays.key) private var laterDays = true
    @AppStorage(Feature.someday.key) private var someday = true
    @AppStorage(Feature.estimates.key) private var estimates = true
    @AppStorage(Feature.focusTimer.key) private var focusTimer = true
    @AppStorage(Feature.sharedList.key) private var sharedList = true
    @AppStorage(Feature.encores.key) private var encores = true
    @AppStorage(Feature.dayCard.key) private var dayCard = true
    @AppStorage(Feature.season.key) private var season = true
    @AppStorage(SettingsKey.dayHours) private var dayHours = Estimate.defaultDayHours
    @AppStorage(SettingsKey.understandPhrases) private var understandsPhrases = true
    @AppStorage(SettingsKey.suggestSteps) private var suggestsSteps = false
    @AppStorage(SettingsKey.suggestUpNext) private var suggestsUpNext = false
    @AppStorage(SettingsKey.meetingPrep) private var prepsMeetings = false
    @AppStorage(SettingsKey.seasonalCostumes) private var seasonalCostumes = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                note("Turn parts of Finito on or off. Turning one off hides it; nothing you made with it is lost.")
                    .padding(.bottom, 16)

                SettingsSection(String(localized: "Planning")) {
                    ToggleRow(title: String(localized: "Later days"), isOn: $laterDays, height: 44)
                    SettingsRule()
                    ToggleRow(title: String(localized: "Someday"), isOn: $someday, height: 44)
                    note("Later days and Someday are the choices in a task’s Plan.")
                        .padding(.bottom, 6)
                    SettingsRule()
                    ToggleRow(title: String(localized: "Understand dates as you type"), isOn: $understandsPhrases, height: 44)
                    note("“Call mum tomorrow”, “pay rent every 1st”, “write report 2h”: the task is planned, repeated or estimated, and the words come off its title.")
                        .padding(.bottom, 6)
                    if StepsModel.isAvailable {
                        ToggleRow(title: String(localized: "Suggest steps for big tasks"), isOn: $suggestsSteps, height: 44)
                        note("Apple Intelligence reads a task’s title on this Mac to suggest smaller tasks, from Plan or Repeat…. Nothing leaves the Mac.")
                            .padding(.bottom, 6)
                    }
                    ToggleRow(title: String(localized: "Suggest Up Next"), isOn: $suggestsUpNext, height: 44)
                        .onChange(of: suggestsUpNext) { _, on in
                            if on { Task { await UpNextCalendar.shared.requestAccess() } }
                        }
                    note("A task that suits the time better than Up Next gets a mark: one that fits before your next event, a quick one late in the day. From the clock, the estimates and, if you allow it, your calendar, on this Mac.")
                        .padding(.bottom, 6)
                    ToggleRow(title: String(localized: "Offer prep for meetings"), isOn: $prepsMeetings, height: 44)
                        .onChange(of: prepsMeetings) { _, on in
                            if on { Task { await UpNextCalendar.shared.requestAccess() } }
                        }
                    note("Today’s next meeting with others invited shows at the end of the list as a task to add, such as “Prep for Design review”. From your calendar, on this Mac.")
                        .padding(.bottom, 10)
                }

                SettingsSection(String(localized: "Estimates")) {
                    ToggleRow(title: String(localized: "Time estimates"), isOn: $estimates, height: 44)
                    if estimates {
                        SliderRow(title: String(localized: "A full day"), value: $dayHours, range: 2...12, step: 0.5,
                                  detail: Estimate.short(Int(dayHours * 60)), top: 8, bottom: 4)
                    }
                    note("Give tasks an estimate from Plan or Repeat…. When today’s add up to more than a full day, Today says so.")
                        .padding(.bottom, 10)
                }

                SettingsSection(String(localized: "Today")) {
                    ToggleRow(title: String(localized: "Focus timer"), isOn: $focusTimer, height: 44)
                    note("The focus timer sits on the Up Next card.")
                        .padding(.bottom, 10)
                }

                SettingsSection(String(localized: "Gazza")) {
                    ToggleRow(title: String(localized: "Encores"), isOn: $encores, height: 44)
                    SettingsRule()
                    ToggleRow(title: String(localized: "Share the finished day"), isOn: $dayCard, height: 44)
                    SettingsRule()
                    ToggleRow(title: String(localized: "La Stagione"), isOn: $season, height: 44)
                    // Only once a costume has been drawn.
                    if GazzaWardrobe.hasAnyCostume {
                        SettingsRule()
                        ToggleRow(title: String(localized: "Gazza dresses for the season"), isOn: $seasonalCostumes, height: 44)
                    }
                    note("Encores count the days in a row the list is cleared. A finished day can be shared as a picture, without task titles. La Stagione looks back on a year, under Completed.")
                        .padding(.bottom, 10)
                }

                SettingsSection(String(localized: "Sharing")) {
                    ToggleRow(title: String(localized: "Shared list"), isOn: $sharedList, height: 44)
                    note("A list you share with someone through iCloud, from Settings. Off hides it in Settings and in Plan while you’re not on one.")
                        .padding(.bottom, 10)
                }
            }
            .padding(.horizontal, MacPage.inset)
            .padding(.top, 28)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.never)
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.text(12.5))
            .italic()
            .foregroundStyle(Theme.faded)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A bold faded label over a paper card, as in the sketch's settings.
private struct SettingsSection<Content: View>: View {
    let title: String
    var bottom: CGFloat = 21
    @ViewBuilder let content: Content
    init(_ title: String, bottom: CGFloat = 21, @ViewBuilder content: () -> Content) {
        self.title = title
        self.bottom = bottom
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
        .padding(.bottom, bottom)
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
