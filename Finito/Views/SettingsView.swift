import SwiftUI
import UIKit

// MARK: - Settings (i15, i16, i17)

struct SettingsView: View {
    @AppStorage(SettingsKey.sound) private var soundOn = true
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @AppStorage(SettingsKey.appearance) private var appearance = AppAppearance.system.rawValue
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CloudSync.self) private var sync: CloudSync?
    @State private var showOnboarding = false
    @State private var iconName = UIApplication.shared.alternateIconName
    @State private var iconIsChanging = false
    @State private var showIconPicker = false
    @State private var iconError: String?

    private static let alternateIcon = "FinitoAlternate"

    var body: some View {
        SketchPage(title: "Settings", trailing: ("Done", { dismiss() }), headerID: "settingsHeader") {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    tileLands
                    syncSection
                    appearanceSection
                    finito
                    GazzaPortrait(pose: .confident)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .frame(height: 110)
                        .padding(.top, 20)
                }
                .padding(.horizontal, sketchInset)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
        }
        .overlay { overlays }
        .fullScreenCover(isPresented: $showOnboarding) {
            FinitoOnboarding { showOnboarding = false }
        }
        #if DEBUG
        .task {
            // UI tests can't make the system refuse an icon change, so they ask for the alert.
            if ProcessInfo.processInfo.arguments.contains("-FinitoIconError") {
                iconError = "The operation couldn’t be completed."
            }
        }
        #endif
    }

    // MARK: Sections

    private var tileLands: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: "When a task is completed")
                .padding(.top, 23)
            VStack(spacing: 0) {
                Toggle(isOn: $soundOn) { rowTitle("Sound") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.top, 16).padding(.bottom, 8)
                    .accessibilityIdentifier("soundToggle")
                SketchRule(opacity: 0.61).padding(.trailing, 1)
                Toggle(isOn: $hapticsOn) { rowTitle("Haptics") }
                    .toggleStyle(SketchToggleStyle())
                    .padding(.top, 13).padding(.bottom, 12)
                    .accessibilityIdentifier("hapticsToggle")
            }
            .padding(.leading, 15)
            .padding(.trailing, 13)
            .sketchCard()
            .padding(.top, 9)
            footnote("Sound follows your ringer switch.")
                .padding(.top, 17)
            footnote("With Reduce Motion, tasks finish in place.")
                .padding(.top, 12)
        }
    }

    private var syncSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: "Sync")
                .padding(.top, 25)
            HStack {
                rowTitle("iCloud")
                Spacer(minLength: 8)
                Text(sync?.statusText ?? String(localized: "Off in demo mode"))
                    .font(Theme.text(13.5))
                    .foregroundStyle(Theme.faded)
                    .lineLimit(1)
            }
            .padding(.leading, 15)
            .padding(.trailing, 14)
            .frame(height: 55)
            .sketchCard()
            .accessibilityElement(children: .combine)
            .padding(.top, 8)
            footnote("Tasks and history sync through your private iCloud.")
                .padding(.top, 16)
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: "Appearance")
                .padding(.top, 25)
            PencilSegments(selection: $appearance)
                .padding(9)
                .sketchCard()
                .padding(.top, 8)
        }
    }

    private var finito: some View {
        VStack(alignment: .leading, spacing: 0) {
            SketchSectionLabel(title: "Finito")
                .padding(.top, 25)
            VStack(spacing: 0) {
                Button { showOnboarding = true } label: {
                    linkRow("Show welcome guide", detail: nil)
                }
                .buttonStyle(.plain)
                .padding(.top, 21).padding(.bottom, 8)
                .accessibilityIdentifier("showWelcomeGuide")
                if UIApplication.shared.supportsAlternateIcons {
                    SketchRule(opacity: 0.57).padding(.trailing, 1)
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { showIconPicker = true }
                    } label: {
                        linkRow("App icon", detail: iconName == Self.alternateIcon ? "Mozzarella" : "Pomodoro")
                    }
                    .buttonStyle(.plain)
                    .disabled(iconIsChanging)
                    .padding(.top, 18).padding(.bottom, 14)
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

    private func rowTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(Theme.text(16.5, .medium))
            .foregroundStyle(Theme.ink)
    }

    private func footnote(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(Theme.text(14))
            .foregroundStyle(Theme.faded)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 3)
    }

    private func linkRow(_ title: LocalizedStringKey, detail: String?) -> some View {
        HStack(spacing: 0) {
            rowTitle(title)
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(Theme.text(13.5))
                    .foregroundStyle(Theme.faded)
                    .padding(.trailing, 9)
            }
            SketchGlyph(kind: .right, size: 14)
                .padding(.trailing, -6)
        }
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

/// A pencil segmented control for System, Light and Dark.
private struct PencilSegments: View {
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppAppearance.allCases) { option in
                let selected = option.rawValue == selection
                Button { selection = option.rawValue } label: {
                    Text(option.title)
                        .font(Theme.text(15, selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Theme.ink : Theme.faded)
                        .frame(maxWidth: .infinity, minHeight: 37)
                        .background {
                            if selected {
                                SketchShape(radius: 9).fill(Theme.highlight)
                                    .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: 0.8) }
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("appearance-\(option.rawValue)")
            }
        }
        .animation(.snappy(duration: 0.2), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("appearancePicker")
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

/// The bottom sheet with the two app icons (i16).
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
                    Text("App icon")
                        .font(Theme.text(27, .heavy))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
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
                HStack(spacing: 13) {
                    cell("Pomodoro", image: "IconPreviewPomodoro", value: nil)
                    cell("Mozzarella", image: "IconPreviewMozzarella", value: "FinitoAlternate")
                }
                .padding(.leading, 19)
                .padding(.trailing, 18)
                .padding(.top, 27)
                Button("Done") { choose(pick) }
                    .buttonStyle(SketchButtonStyle(primary: true, height: 43))
                    .padding(.horizontal, 17)
                    .padding(.top, 41)
                    .padding(.bottom, 31)
                    .accessibilityIdentifier("iconPickerDone")
            }
            .sketchCard(radius: 22)
            .padding(.horizontal, 9)
            .padding(.bottom, 9)
        }
        .ignoresSafeArea(edges: .bottom)
        .accessibilityAddTraits(.isModal)
    }

    private func cell(_ name: LocalizedStringKey, image: String, value: String?) -> some View {
        let selected = pick == value
        return Button { pick = value } label: {
            VStack(spacing: 0) {
                Image(decorative: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 83, height: 83)
                    .clipShape(SketchShape(radius: 16))
                    .padding(.top, 14)
                Text(name)
                    .font(Theme.text(17, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 15)
                SketchCheck(size: 16, done: selected)
                    .padding(.top, 5)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 168, maxHeight: 168)
            .sketchCard(fill: selected ? Theme.highlight : Theme.paper)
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
        .accessibilityIdentifier("iconErrorAlert")
    }
}
