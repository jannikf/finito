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
            toggle("Later days", detail: SettingDetail.laterDays, icon: "calendar", isOn: $laterDays, id: "laterDaysToggle")
            rule
            toggle("Someday", detail: SettingDetail.someday, icon: "tray", isOn: $someday, id: "somedayToggle")
            rule
            toggle("Understand dates as you type", detail: SettingDetail.phrases, icon: "text.magnifyingglass",
                   isOn: $understandsPhrases, id: "phrasesToggle")
            if StepsModel.isAvailable {
                rule
                toggle("Suggest steps for big tasks", detail: SettingDetail.steps, icon: "list.bullet.indent",
                       isOn: $suggestsSteps, id: "stepsToggle")
            }
            rule
            toggle("Suggest Up Next", detail: SettingDetail.upNext, icon: "sparkles", isOn: $suggestsUpNext, id: "upNextToggle")
                .onChange(of: suggestsUpNext) { _, on in
                    if on { Task { await UpNextCalendar.shared.requestAccess() } }
                }
            rule
            toggle("Offer prep for meetings", detail: SettingDetail.meetingPrep, icon: "person.2.wave.2",
                   isOn: $prepsMeetings, id: "meetingPrepToggle")
                .onChange(of: prepsMeetings) { _, on in
                    if on { Task { await UpNextCalendar.shared.requestAccess() } }
                }
        }
    }

    private var estimating: some View {
        section("Estimates") {
            toggle("Time estimates", detail: SettingDetail.estimates, icon: "clock", isOn: $estimates, id: "estimatesToggle")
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
        }
    }

    @ViewBuilder
    private var today: some View {
        section("Today") {
            toggle("Focus timer", detail: SettingDetail.focusTimer, icon: "timer", isOn: $focusTimer, id: "focusTimerToggle")
            // With the focus timer, and only where Live Activities can show (not every iPad),
            // or while it's on.
            if focusTimer && (UpNextActivity.isAvailable || liveActivityOn) {
                rule
                toggle("Focus on the Lock Screen", detail: SettingDetail.lockScreen, icon: "lock.iphone",
                       isOn: $liveActivityOn, id: "liveActivityToggle")
                    .onChange(of: liveActivityOn) { _, _ in UpNextActivity.shared?.refresh() }
            }
        }
    }

    private var gazza: some View {
        section("Gazza") {
            toggle("Encores", detail: SettingDetail.encores, icon: "star", isOn: $encores, id: "encoresToggle")
            rule
            toggle("Share the finished day", detail: SettingDetail.dayCard, icon: "square.and.arrow.up",
                   isOn: $dayCard, id: "dayCardToggle")
            rule
            toggle("La Stagione", detail: SettingDetail.season, icon: "theatermasks", isOn: $season, id: "seasonToggle")
            // Only once a costume has been drawn.
            if GazzaWardrobe.hasAnyCostume {
                rule
                toggle("Gazza dresses for the season", detail: SettingDetail.costumes, icon: "tshirt",
                       isOn: $seasonalCostumes, id: "costumesToggle")
            }
        }
    }

    private var sharing: some View {
        section("Sharing") {
            toggle("Shared list", detail: SettingDetail.sharedList, icon: "person.2", isOn: $sharedList, id: "sharedListToggle")
        }
    }

    // MARK: Pieces

    private func section<Rows: View>(_ title: LocalizedStringResource, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: title))
                .padding(.top, 23)
            VStack(alignment: .leading, spacing: 0) { rows() }
                .padding(.leading, 15)
                .padding(.trailing, 13)
                .sketchCard()
                .padding(.top, 9)
        }
    }

    private var rule: some View { SketchRule(opacity: 0.61).padding(.trailing, 1) }

    /// A setting: its name, and under it a line on what it does.
    private func toggle(_ title: LocalizedStringKey, detail: LocalizedStringResource, icon: String,
                        isOn: Binding<Bool>, id: String) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 3) {
                rowTitle(title, icon: icon)
                Text(detail)
                    .font(Theme.text(13.5))
                    .foregroundStyle(Theme.faded)
                    .lineSpacing(1)
                    .fixedSize(horizontal: false, vertical: true)
                    // Under the name, past the icon.
                    .padding(.leading, 36)
            }
        }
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
