import SwiftUI
import UIKit

// MARK: - Settings (i15, i16, i17)

struct SettingsView: View {
    @AppStorage(SettingsKey.sound) private var soundOn = true
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @AppStorage(SettingsKey.holdDuration) private var holdDuration = HoldCheck.defaultHold
    @AppStorage(SettingsKey.dayHours) private var dayHours = Estimate.defaultDayHours
    @AppStorage(SettingsKey.understandPhrases) private var understandsPhrases = true
    @AppStorage(SettingsKey.suggestSteps) private var suggestsSteps = false
    @AppStorage(SettingsKey.suggestUpNext) private var suggestsUpNext = false
    @AppStorage(SettingsKey.seasonalCostumes) private var seasonalCostumes = true
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(SettingsKey.upNextLiveActivity) private var liveActivityOn = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CloudSync.self) private var sync: CloudSync?
    @Environment(ReminderBridge.self) private var reminders: ReminderBridge?
    @State private var showOnboarding = false
    @State private var iconName = UIApplication.shared.alternateIconName
    @State private var iconIsChanging = false
    @State private var showIconPicker = false
    @State private var iconError: String?


    /// The fold, on the Duo opened up: the sections spread over both pages, none across it.
    var foldX: CGFloat? = nil
    /// Settings is a page of the book (the Duo) rather than laid over the list: there's
    /// nothing to be done with, the column turns to another page.
    var inBook = false

    var body: some View {
        SketchPage(title: String(localized: "Settings"), trailing: inBook ? nil : (String(localized: "Done"), { dismiss() }), headerID: "settingsHeader") {
            if let foldX { spread(foldX: foldX) } else { column }
        }
        .overlay { overlays }
        .fullScreenCover(isPresented: $showOnboarding) {
            FinitoOnboarding { showOnboarding = false }
        }
        #if DEBUG
        .task {
            // UI tests can't make the system refuse an icon change, so they ask for the alert.
            if Launch.has(.iconError) {
                iconError = "The operation couldn’t be completed."
            }
        }
        #endif
    }

    /// Finishing a task on the left page; where it's kept and how it looks on the right.
    private func spread(foldX: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            page {
                completing
                tileLands
                planning
                lockScreenSection
                remindersSection
            }
            .frame(width: foldX)
            page {
                syncSection
                appearanceSection
                finito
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

    private var column: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                completing
                tileLands
                planning
                lockScreenSection
                remindersSection
                syncSection
                appearanceSection
                finito
                ReferenceGazza(asset: "GazzaRevealConfident")
                    .frame(width: 120, height: 160)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.top, 20)
            }
            .padding(.horizontal, sketchInset)
            .padding(.bottom, 30)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: Sections

    private var completing: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "Completing a task"))
                .padding(.top, 23)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    rowTitle("Hold for", icon: "hand.tap")
                    Spacer(minLength: 8)
                    Text(HoldCheck.holdLabel(holdDuration))
                        .font(Theme.text(14))
                        .foregroundStyle(Theme.faded)
                        .monospacedDigit()
                }
                // The slider below says both.
                .accessibilityHidden(true)
                SketchSlider(value: $holdDuration, range: 0...HoldCheck.longestHold, step: 0.05)
                    .accessibilityLabel("Hold to complete")
                    .accessibilityValue(HoldCheck.holdLabel(holdDuration))
                    .accessibilityIdentifier("holdSlider")
            }
            .padding(.top, 15).padding(.bottom, 12)
            .padding(.leading, 15)
            .padding(.trailing, 13)
            .sketchCard()
            .padding(.top, 9)
            footnote("How long you hold a task’s circle to finish it. All the way left, a tap does it.")
                .padding(.top, 8)
        }
    }

    private var planning: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "Planning"))
                .padding(.top, 23)
            VStack(alignment: .leading, spacing: 0) {
                Toggle(isOn: $understandsPhrases) { rowTitle("Understand dates as you type", icon: "text.magnifyingglass") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.top, 13).padding(.bottom, 12)
                    .accessibilityIdentifier("phrasesToggle")
                if StepsModel.isAvailable {
                    SketchRule(opacity: 0.61).padding(.trailing, 1)
                    Toggle(isOn: $suggestsSteps) { rowTitle("Suggest steps for big tasks", icon: "list.bullet.indent") }
                        .toggleStyle(SketchToggleStyle())
                        .padding(.top, 13).padding(.bottom, 12)
                        .accessibilityIdentifier("stepsToggle")
                }
                SketchRule(opacity: 0.61).padding(.trailing, 1)
                Toggle(isOn: $suggestsUpNext) { rowTitle("Suggest Up Next", icon: "sparkles") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.top, 13).padding(.bottom, 12)
                    .accessibilityIdentifier("upNextToggle")
                    .onChange(of: suggestsUpNext) { _, on in
                        if on { Task { await UpNextCalendar.shared.requestAccess() } }
                    }
            }
            .padding(.leading, 15)
            .padding(.trailing, 13)
            .sketchCard()
            .padding(.top, 9)
            footnote(StepsModel.isAvailable
                     ? "“Call mum tomorrow”, “pay rent every 1st”, “write report 2h”: the task is planned, repeated or estimated, and those words come off its title. Suggested steps come from Apple Intelligence reading the task’s title on this device. Suggest Up Next marks a task that suits the time better, from the clock, the estimates and, if you allow it, your calendar, all on this device."
                     : "“Call mum tomorrow”, “pay rent every 1st”, “write report 2h”: the task is planned, repeated or estimated, and those words come off its title. Suggest Up Next marks a task that suits the time better, from the clock, the estimates and, if you allow it, your calendar, all on this device.")
                .padding(.top, 8)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    rowTitle("A full day", icon: "clock")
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
            .padding(.leading, 15)
            .padding(.trailing, 13)
            .sketchCard()
            .padding(.top, 9)
            footnote("Give a task an estimate from its repeat button. When today’s add up to more than this, Today says so.")
                .padding(.top, 8)
        }
    }

    private var tileLands: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "When a task is completed"))
                .padding(.top, 23)
            VStack(spacing: 0) {
                Toggle(isOn: $soundOn) { rowTitle("Sound", icon: "speaker.wave.2") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.top, 16).padding(.bottom, 8)
                    .accessibilityIdentifier("soundToggle")
                if soundOn {
                    FinishSoundPicker()
                        .padding(.leading, -6).padding(.trailing, -4)
                        .padding(.bottom, 10)
                }
                SketchRule(opacity: 0.61).padding(.trailing, 1)
                Toggle(isOn: $hapticsOn) { rowTitle("Haptics", icon: "waveform") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.top, 13).padding(.bottom, 12)
                    .accessibilityIdentifier("hapticsToggle")
            }
            .padding(.leading, 15)
            .padding(.trailing, 13)
            .sketchCard()
            .padding(.top, 9)
            footnote("The sound plays once the last task is done, and follows your ringer switch.")
                .padding(.top, 8)
        }
    }

    /// Only where Live Activities can show (not every iPad), or while it's on, so it can be turned off.
    @ViewBuilder
    private var lockScreenSection: some View {
        if UpNextActivity.isAvailable || liveActivityOn {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "Lock Screen"))
                .padding(.top, 23)
            Toggle(isOn: $liveActivityOn) { rowTitle("Up Next on the Lock Screen", icon: "lock.iphone") }
                .toggleStyle(SketchToggleStyle())
                .padding(.vertical, 12)
                .padding(.leading, 15)
                .padding(.trailing, 13)
                .sketchCard()
                .padding(.top, 9)
                .accessibilityIdentifier("liveActivityToggle")
                .onChange(of: liveActivityOn) { _, _ in UpNextActivity.shared?.refresh() }
            footnote("Your Up Next task stays on the Lock Screen and in the Dynamic Island, with its circle to finish it.")
                .padding(.top, 8)
        }
        }
    }

    @ViewBuilder
    private var remindersSection: some View {
        if let reminders {
            VStack(alignment: .leading, spacing: 0) {
                SketchSectionLabel(title: String(localized: "Apple Reminders"))
                    .padding(.top, 25)
                RemindersSettingsRows(bridge: reminders, rowHeight: 55, icon: "checklist")
                    .padding(.leading, 15)
                    .padding(.trailing, 13)
                    .sketchCard()
                    .padding(.top, 8)
                RemindersFootnote(bridge: reminders)
                    .padding(.top, 8)
            }
            .onAppear { reminders.recheckAccess() }
        }
    }

    private var syncSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "Sync"))
                .padding(.top, 25)
            AdaptiveRow { stacked in
                rowTitle("iCloud", icon: "icloud")
                if !stacked { Spacer(minLength: 8) }
                Text(CloudSync.statusText(of: sync))
                    .font(Theme.text(13.5))
                    .foregroundStyle(Theme.faded)
                    .lineLimit(stacked ? nil : 1)
            }
            .padding(.leading, 15)
            .padding(.trailing, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 55, alignment: .leading)
            .sketchCard()
            .accessibilityElement(children: .combine)
            .padding(.top, 8)
            footnote("Tasks and history sync through your private iCloud.")
                .padding(.top, 8)
            SketchSectionLabel(title: String(localized: "Shared list"))
                .padding(.top, 25)
            SharedListControls(sync: sync)
                .padding(.leading, 15)
                .padding(.trailing, 14)
                .padding(.vertical, 12)
                .sketchCard()
                .padding(.top, 8)
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "Appearance"))
                .padding(.top, 25)
            PencilChoice.appearance($appearance, height: 37, outline: 0.8)
                .padding(9)
                .sketchCard()
                .padding(.top, 8)
            // Only once a costume has been drawn.
            if GazzaWardrobe.hasAnyCostume {
                Toggle(isOn: $seasonalCostumes) { rowTitle("Gazza dresses for the season", icon: "theatermasks") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.vertical, 12)
                    .padding(.leading, 15)
                    .padding(.trailing, 13)
                    .sketchCard()
                    .padding(.top, 9)
                    .accessibilityIdentifier("costumesToggle")
            }
        }
    }

    private var finito: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: String(localized: "Finito"))
                .padding(.top, 25)
            VStack(spacing: 0) {
                Button { showOnboarding = true } label: {
                    linkRow("Show welcome guide", detail: nil)
                }
                .buttonStyle(.plain)
                .padding(.vertical, 2)
                .accessibilityIdentifier("showWelcomeGuide")
                if UIApplication.shared.supportsAlternateIcons {
                    SketchRule(opacity: 0.57).padding(.trailing, 1)
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { showIconPicker = true }
                    } label: {
                        linkRow("App icon", detail: String(localized: AppIconChoice.all.first { $0.iconName == iconName }?.title ?? "Pomodoro"))
                    }
                    .buttonStyle(.plain)
                    .disabled(iconIsChanging)
                    .padding(.vertical, 2)
                    .accessibilityIdentifier("appIconRow")
                }
            }
            .padding(.leading, 15)
            .padding(.trailing, 14)
            .sketchCard()
            .padding(.top, 8)
        }
    }

    // MARK: Pieces

    private func rowTitle(_ title: LocalizedStringKey, icon: String? = nil) -> some View {
        HStack(spacing: 13) {
            if let icon { Image(systemName: icon).font(.system(size: 19, weight: .regular)).frame(width: 23).accessibilityHidden(true) }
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

    private func linkRow(_ title: LocalizedStringKey, detail: String?) -> some View {
        HStack(spacing: 0) {
            AdaptiveRow(spacing: 0) { stacked in
                rowTitle(title)
                if !stacked { Spacer(minLength: 8) }
                if let detail {
                    Text(detail)
                        .font(Theme.text(13.5))
                        .foregroundStyle(Theme.faded)
                        .padding(.trailing, 9)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            SketchGlyph(kind: .right, size: 14)
                .padding(.trailing, -6)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(detail ?? "")
    }

    // MARK: Overlays

    @ViewBuilder
    private var overlays: some View {
        ZStack {
            if showIconPicker || iconError != nil {
                SketchScrim()
                    .onTapGesture { if iconError == nil { closePicker() } }
                    .transition(.opacity)
            }
            if showIconPicker {
                IconPickerSheet(current: iconName, close: closePicker) { choice in
                    closePicker()
                    changeIcon(to: choice)
                }
                .transition(.move(edge: .bottom))
            }
            if let iconError {
                SketchAlert(title: "Couldn’t change the app icon",
                            message: "Try choosing an app icon again.",
                            detail: iconError) {
                    withAnimation(.easeOut(duration: 0.15)) { self.iconError = nil }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: showIconPicker)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: iconError)
        .allowsHitTesting(showIconPicker || iconError != nil)
    }

    private func closePicker() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { showIconPicker = false }
    }

    private func changeIcon(to name: String?) {
        guard name != iconName, !iconIsChanging else { return }
        iconIsChanging = true
        Task { @MainActor in
            defer { iconIsChanging = false }
            do {
                try await UIApplication.shared.setAlternateIconName(name)
                iconName = UIApplication.shared.alternateIconName
            } catch {
                iconError = error.localizedDescription
            }
        }
    }
}

/// The dimmed page behind the icon sheet and the alert.
private struct SketchScrim: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        (scheme == .dark ? Color.black.opacity(0.45) : Color(red: 0.165, green: 0.114, blue: 0.09).opacity(0.25))
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// The icon name is also its stable identity in the picker; nil restores the primary icon.
private struct AppIconChoice: Identifiable {
    let id: String
    let title: LocalizedStringResource
    let preview: String
    var iconName: String? { id == "AppIcon" ? nil : id }

    static let all: [AppIconChoice] = [
        .init(id: "AppIcon", title: "Pomodoro", preview: "IconPreviewPomodoro"),
        .init(id: "FinitoAlternate", title: "Mozzarella", preview: "IconPreviewMozzarella"),
        .init(id: "FinitoDiva", title: "Diva", preview: "IconPreviewDiva"),
        .init(id: "FinitoTomato", title: "Tomato", preview: "IconPreviewTomato"),
        .init(id: "FinitoRoyal", title: "Royalty", preview: "IconPreviewRoyal"),
        .init(id: "FinitoEspresso", title: "Espresso", preview: "IconPreviewEspresso"),
        .init(id: "FinitoCurtain", title: "Curtain Call", preview: "IconPreviewCurtain"),
        .init(id: "FinitoMasterpiece", title: "Masterpiece", preview: "IconPreviewMasterpiece"),
    ]
}

/// Scrollable choices keep the header and confirmation within reach on smaller screens.
private struct IconPickerSheet: View {
    let current: String?
    let close: () -> Void
    let choose: (String?) -> Void
    @State private var pick: String?

    init(current: String?, close: @escaping () -> Void, choose: @escaping (String?) -> Void) {
        self.current = current
        self.close = close
        self.choose = choose
        _pick = State(initialValue: current)
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    NotebookTitle(title: String(localized: "App icon"), size: 27)
                    Spacer()
                    Button(action: close) { SketchGlyph(kind: .close, size: 20).padding(6) }
                        .buttonStyle(.plain)
                        .padding(.top, 1)
                        .padding(.trailing, -6)
                        .accessibilityLabel("Close")
                        .accessibilityIdentifier("closeIconPicker")
                }
                .padding(.leading, 18)
                .padding(.trailing, 28)
                .padding(.top, 25)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        ForEach(AppIconChoice.all) { choice in
                            cell(choice.title, image: choice.preview, value: choice.iconName)
                        }
                    }
                    .padding(.horizontal, 19)
                    .padding(.vertical, 8)
                }
                .frame(maxHeight: 430)
                .padding(.top, 19)
                .accessibilityIdentifier("appIconChoices")
                Button("Done") { choose(pick) }
                    .buttonStyle(SketchButtonStyle(primary: true, height: 43))
                    .padding(.horizontal, 17)
                    .padding(.top, 20)
                    .padding(.bottom, 31)
                    .accessibilityIdentifier("iconPickerDone")
            }
            .sketchCard(radius: 22)
            .padding(.horizontal, 9)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            // VoiceOver's two-finger scrub closes it, as tapping the page behind does.
            .accessibilityAction(.escape) { close() }
            .padding(.bottom, 9)
        }
        .ignoresSafeArea(edges: .bottom)
        .accessibilityAddTraits(.isModal)
    }

    private func cell(_ name: LocalizedStringResource, image: String, value: String?) -> some View {
        let selected = pick == value
        return Button { pick = value } label: {
            VStack(spacing: 10) {
                Image(decorative: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 23))
                    .overlay { RoundedRectangle(cornerRadius: 23).stroke(Theme.ink.opacity(0.35), lineWidth: 0.6) }
                    .overlay(alignment: .bottomTrailing) {
                        if selected {
                            Circle().fill(Theme.slip)
                                .overlay { Circle().stroke(Theme.pomodoro, lineWidth: 2) }
                                .overlay { SketchGlyph(kind: .check, size: 18, color: Theme.pomodoro) }
                                .frame(width: 29, height: 29)
                                .offset(x: 3, y: 3)
                        }
                    }
                Text(name)
                    .font(Theme.text(16, .medium))
                    .foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 150)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A sketch-styled alert card (i17).
private struct SketchAlert: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var detail: String? = nil
    let dismiss: () -> Void

    var body: some View {
        GeometryReader { g in
            VStack(spacing: 0) {
                Text(title)
                    .font(Theme.text(23, .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(3)
                    .padding(.horizontal, 14)
                    .padding(.top, 25)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(Theme.text(15.5))
                    .foregroundStyle(Theme.faded)
                    .padding(.horizontal, 22)
                    .padding(.top, 6)
                    .accessibilityHint(detail ?? "")
                Button("OK", action: dismiss)
                    .buttonStyle(SketchButtonStyle(primary: true, height: 40))
                    .padding(.horizontal, 17)
                    .padding(.top, 44)
                    .padding(.bottom, 19)
                    .accessibilityIdentifier("alertOK")
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .sketchCard(radius: 18)
            .background {
                SketchShape(radius: 18).fill(Color(red: 0.165, green: 0.114, blue: 0.09).opacity(0.18))
                    .offset(x: 3, y: 6)
            }
            .padding(.horizontal, 26)
            .padding(.top, (g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom) * 0.36 - g.safeAreaInsets.top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { dismiss() }
        .accessibilityIdentifier("iconErrorAlert")
    }
}
