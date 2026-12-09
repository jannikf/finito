import SwiftUI

/// Settings → Advanced: Finito's newer parts, each to turn on or off. Off hides the part;
/// nothing made with it is lost.
struct AdvancedSettingsView: View {
    @AppStorage(Feature.laterDays.key) private var laterDays = false
    @AppStorage(Feature.someday.key) private var someday = false
    @AppStorage(Feature.estimates.key) private var estimates = true
    @AppStorage(Feature.focusTimer.key) private var focusTimer = false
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
    @AppStorage(SettingsKey.upNextLiveActivity) private var liveActivityOn = false

    /// The fold, on the Duo opened up: the sections spread over both pages.
    var foldX: CGFloat? = nil
    let back: () -> Void

    var body: some View {
        SketchPage(title: String(localized: "Advanced"), back: back, backTitle: "Settings", headerID: "advancedHeader") {
            if let foldX {
                HStack(alignment: .top, spacing: 0) {
                    page { intro; planning; estimating }
                        .frame(width: foldX)
                    page { today; gazza; sharing }
                }
            } else {
                page {
                    intro; planning; estimating; today; gazza; sharing
                }
            }
        }
    }

    private func page<Sections: View>(@ViewBuilder _ sections: () -> Sections) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { sections() }
                .padding(.horizontal, sketchInset)
                .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
    }

    // MARK: Sections

    private var intro: some View {
        footnote("Turn parts of Finito on or off. Turning one off hides it; nothing you made with it is lost.")
            .padding(.top, 18)
    }

    private var planning: some View {
        section("Planning") {
            toggle("Later days", icon: "calendar", isOn: $laterDays, id: "laterDaysToggle")
            rule
            toggle("Someday", icon: "tray", isOn: $someday, id: "somedayToggle")
            rule
            toggle("Understand dates as you type", icon: "text.magnifyingglass", isOn: $understandsPhrases, id: "phrasesToggle")
            if StepsModel.isAvailable {
                rule
                toggle("Suggest steps for big tasks", icon: "list.bullet.indent", isOn: $suggestsSteps, id: "stepsToggle")
            }
            rule
            toggle("Suggest Up Next", icon: "sparkles", isOn: $suggestsUpNext, id: "upNextToggle")
                .onChange(of: suggestsUpNext) { _, on in
                    if on { Task { await UpNextCalendar.shared.requestAccess() } }
                }
            rule
            toggle("Offer prep for meetings", icon: "person.2.wave.2", isOn: $prepsMeetings, id: "meetingPrepToggle")
                .onChange(of: prepsMeetings) { _, on in
                    if on { Task { await UpNextCalendar.shared.requestAccess() } }
                }
        } note: {
            footnote(StepsModel.isAvailable
                     ? "Later days and Someday are the choices in a task’s Plan. “Call mum tomorrow”, “pay rent every 1st”, “write report 2h”: the task is planned, repeated or estimated, and those words come off its title. Suggested steps come from Apple Intelligence reading the task’s title on this device. Suggest Up Next marks a task that suits the time better, from the clock, the estimates and, if you allow it, your calendar, all on this device. Prep for meetings offers today’s next meeting with others invited as a task, at the end of the list."
                     : "Later days and Someday are the choices in a task’s Plan. “Call mum tomorrow”, “pay rent every 1st”, “write report 2h”: the task is planned, repeated or estimated, and those words come off its title. Suggest Up Next marks a task that suits the time better, from the clock, the estimates and, if you allow it, your calendar, all on this device. Prep for meetings offers today’s next meeting with others invited as a task, at the end of the list.")
        }
    }

    private var estimating: some View {
        section("Estimates") {
            toggle("Time estimates", icon: "clock", isOn: $estimates, id: "estimatesToggle")
            if estimates {
                rule
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        rowTitle("A full day", icon: "sun.max")
                        Spacer(minLength: 8)
                        Text(Estimate.short(Int(dayHours * 60)))
                            .font(Theme.text(14))
                            .foregroundStyle(Theme.faded)
                            .monospacedDigit()
                    }
                    .accessibilityHidden(true)
                    SketchSlider(value: $dayHours, range: 2...12, step: 0.5)
                        .accessibilityLabel("A full day")
                        .accessibilityValue(Estimate.spoken(Int(dayHours * 60)))
                }
                .padding(.top, 15).padding(.bottom, 12)
            }
        } note: {
            footnote("Give a task an estimate from its Plan. When today’s add up to more than a full day, Today says so.")
        }
    }

    @ViewBuilder
    private var today: some View {
        section("Today") {
            toggle("Focus timer", icon: "timer", isOn: $focusTimer, id: "focusTimerToggle")
            // Only where Live Activities can show (not every iPad), or while it's on.
            if UpNextActivity.isAvailable || liveActivityOn {
                rule
                toggle("Up Next on the Lock Screen", icon: "lock.iphone", isOn: $liveActivityOn, id: "liveActivityToggle")
                    .onChange(of: liveActivityOn) { _, _ in UpNextActivity.shared?.refresh() }
            }
        } note: {
            footnote("The focus timer sits on the Up Next card. On the Lock Screen and in the Dynamic Island, Up Next keeps its circle to finish it.")
        }
    }

    private var gazza: some View {
        section("Gazza") {
            toggle("Encores", icon: "star", isOn: $encores, id: "encoresToggle")
            rule
            toggle("Share the finished day", icon: "square.and.arrow.up", isOn: $dayCard, id: "dayCardToggle")
            rule
            toggle("La Stagione", icon: "theatermasks", isOn: $season, id: "seasonToggle")
            // Only once a costume has been drawn.
            if GazzaWardrobe.hasAnyCostume {
                rule
                toggle("Gazza dresses for the season", icon: "tshirt", isOn: $seasonalCostumes, id: "costumesToggle")
            }
        } note: {
            footnote("Encores count the days in a row the list is cleared. A finished day can be shared as a picture, without task titles. La Stagione looks back on a year, under Completed.")
        }
    }

    private var sharing: some View {
        section("Sharing") {
            toggle("Shared list", icon: "person.2", isOn: $sharedList, id: "sharedListToggle")
        } note: {
            footnote("A list you share with someone through iCloud, from Settings. Off hides it in Settings and in Plan while you’re not on one.")
        }
    }

    // MARK: Pieces

    private func section<Rows: View, Note: View>(_ title: LocalizedStringResource, @ViewBuilder rows: () -> Rows,
                                                 @ViewBuilder note: () -> Note) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: title))
                .padding(.top, 23)
            VStack(alignment: .leading, spacing: 0) { rows() }
                .padding(.leading, 15)
                .padding(.trailing, 13)
                .sketchCard()
                .padding(.top, 9)
            note()
                .padding(.top, 8)
        }
    }

    private var rule: some View { SketchRule(opacity: 0.61).padding(.trailing, 1) }

    private func toggle(_ title: LocalizedStringKey, icon: String, isOn: Binding<Bool>, id: String) -> some View {
        Toggle(isOn: isOn) { rowTitle(title, icon: icon) }
            .toggleStyle(SketchToggleStyle())
            .padding(.top, 13).padding(.bottom, 12)
            .accessibilityIdentifier(id)
    }

    private func rowTitle(_ title: LocalizedStringKey, icon: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.system(size: 19, weight: .regular)).frame(width: 23).accessibilityHidden(true)
            Text(title).font(Theme.text(16.5, .medium))
        }
        .foregroundStyle(Theme.ink)
    }

    private func footnote(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.text(13))
            .italic()
            .foregroundStyle(Theme.faded)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 3)
    }
}
