import SwiftUI

/// Three short acts. All words are live text; artwork contains neither copy nor controls.
struct FinitoOnboarding: View {
    static let seenKey = "finito.onboarding.v1.seen"
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Page = .plan

    private enum Page: Int, CaseIterable {
        case plan, doTask, finito

        var heading: String {
            switch self {
            case .plan: String(localized: "Plan.")
            case .doTask: String(localized: "Do.")
            case .finito: String(localized: "Finito!")
            }
        }
        var detail: String {
            switch self {
            case .plan: String(localized: "Put the next thing on your list.")
            case .doTask: String(localized: "Finish one task at a time.")
            case .finito: String(localized: "See what you’ve finished today and on previous days.")
            }
        }
        var line: String {
            switch self {
            case .plan: String(localized: "Every masterpiece needs a beginning.")
            case .doTask: String(localized: "A little tempo, darling.")
            case .finito: String(localized: "I shall accept the applause.")
            }
        }
        /// Each drawing holds its head somewhere else, so the line is aimed per page: how
        /// far the words drop toward Gazza, and the run from under them to his beak.
        var speechDrop: CGFloat {
            switch self {
            case .plan: 37
            case .doTask: 71
            case .finito: 85
            }
        }
        var pointer: SpeechPointer {
            switch self {
            case .plan: SpeechPointer(to: CGSize(width: 14, height: 30), bow: 7)
            case .doTask: SpeechPointer(to: CGSize(width: 18, height: 30), bow: 7)
            // He is bowing, beak to the floor: the line points at his head.
            case .finito: SpeechPointer(to: CGSize(width: -12, height: 30), bow: -7)
            }
        }
        var asset: String {
            switch self {
            case .plan: "GazzaWelcomePlan"
            case .doTask: "GazzaWelcomeDo"
            case .finito: "GazzaWelcomeBow"
            }
        }
        var following: Page? { Page(rawValue: rawValue + 1) }
        var previous: Page? { Page(rawValue: rawValue - 1) }
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(spacing: 0) {
                        Text(page.heading)
                            .font(Theme.text(48, .bold))
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                            .padding(.top, 18)
                        NotebookUnderline(width: page == .finito ? 150 : 115)
                            .padding(.top, 3)
                        GazzaSpeech(text: page.line, size: 30, pointer: page.pointer)
                            .frame(width: 200, height: 92, alignment: .bottom)
                            .offset(y: page.speechDrop)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, 67)
                            .padding(.top, 16)
                        ReferenceGazza(asset: page.asset)
                            .frame(height: min(305, geometry.size.height * 0.40))
                            .frame(maxWidth: .infinity)
                            .overlay(alignment: page == .plan ? .topTrailing : .bottomTrailing) {
                                if page != .finito {
                                    HStack(spacing: 10) {
                                        SketchCheck(size: 20, done: page == .doTask)
                                        SketchRule()
                                    }
                                    .frame(width: 110, height: 65)
                                    .padding(.horizontal, 12)
                                    .notebookCard()
                                    .rotationEffect(.degrees(page == .plan ? 2 : -3))
                                    .padding(.top, page == .plan ? 75 : 0)
                                    .padding(.bottom, page == .doTask ? 12 : 0)
                                    .padding(.trailing, 0)
                                }
                            }
                            .padding(.horizontal, 25)
                        Text(page.detail)
                            .font(Theme.text(20, .medium))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 28)
                            .padding(.top, 22)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 18)
                    .id(page)
                    .transition(.opacity)
                }
                .scrollIndicators(.hidden)
                dots.padding(.top, 12)
                buttons.padding(.top, 24).padding(.bottom, 20)
            }
        }
        .background { SketchPaper().ignoresSafeArea() }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 30).onEnded { drag in
            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
            if drag.translation.width < 0, let next = page.following { go(to: next) }
            if drag.translation.width > 0, let previous = page.previous { go(to: previous) }
        })
        .tint(Theme.accent)
    }

    private var topBar: some View {
        ZStack(alignment: .trailing) {
            Image(decorative: "FinitoWordmark")
                .resizable().scaledToFit()
                .frame(width: 91, height: 40)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Finito")
            Button("Skip", action: close)
                .buttonStyle(.plain)
                .font(Theme.text(15, .semibold))
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 44, minHeight: 44)
                .padding(.trailing, 23)
                .accessibilityIdentifier("onboardingSkip")
        }
        .padding(.top, 7)
    }

    private var dots: some View {
        HStack(spacing: 10) {
            ForEach(Page.allCases, id: \.self) { p in
                Circle()
                    .fill(p == page ? Theme.accent : .clear)
                    .overlay { Circle().stroke(p == page ? Theme.accent : Theme.ink, lineWidth: 1) }
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(page.rawValue + 1) of 3")
        .accessibilityIdentifier("onboardingPage")
    }

    private var buttons: some View {
        HStack(spacing: 14) {
            if let previous = page.previous {
                Button("Back") { go(to: previous) }
                    .buttonStyle(SketchButtonStyle(primary: false, height: 51))
                    .frame(width: 83)
            }
            if let following = page.following {
                Button("Next") { go(to: following) }
                    .buttonStyle(SketchButtonStyle(height: 51))
            } else {
                Button("Get started", action: close)
                    .buttonStyle(SketchButtonStyle(height: 51))
            }
        }
        .padding(.horizontal, 23)
    }

    private func go(to page: Page) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { self.page = page }
    }
}
