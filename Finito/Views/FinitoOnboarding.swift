import SwiftUI

/// The three welcome pages (sketches i18–i20): the wordmark and a red Skip, Gazza's art, a
/// handwritten heading underlined in red pencil, a line of copy, page dots, Back and Next.
/// Positions follow the sketch drawing code on its 402 × 874 canvas.
struct FinitoOnboarding: View {
    static let seenKey = "finito.onboarding.v1.seen"

    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page: Page = .plan

    private static let inset: CGFloat = 23

    private enum Page: Int, CaseIterable {
        case plan, doTask, finito

        var heading: LocalizedStringKey {
            switch self {
            case .plan: "Plan."
            case .doTask: "Do."
            case .finito: "Finito!"
            }
        }

        var detail: LocalizedStringKey {
            switch self {
            case .plan: "Put the next thing on your list."
            case .doTask: "Finish one task and drop it in today’s tray."
            case .finito: "See what you’ve finished today, and every day before."
            }
        }

        var art: String {
            switch self {
            case .plan: "FinitoOnboardingPlan"
            case .doTask: "FinitoOnboardingDo"
            case .finito: "FinitoOnboardingFinito"
            }
        }

        var following: Page? { Page(rawValue: rawValue + 1) }
        var previous: Page? { Page(rawValue: rawValue - 1) }
    }

    var body: some View {
        GeometryReader { outer in
            // Full screen, the page is laid out from the top of the screen as in the sketch;
            // in a sheet there is no status bar to clear, so everything moves up a little.
            let shift: CGFloat = outer.safeAreaInsets.top > 30 ? 0 : -30
            let height = outer.size.height + outer.safeAreaInsets.top + outer.safeAreaInsets.bottom
            let artHeight = min(346, max(150, height + shift - 528))

            VStack(spacing: 0) {
                topBar
                    .padding(.top, 51 + shift - outer.safeAreaInsets.top)
                pageBody(artHeight: artHeight)
                Spacer(minLength: 12)
                dots
                buttons
                    .padding(.top, 45)
                    .padding(.bottom, max(12, 79 - outer.safeAreaInsets.bottom))
            }
            .frame(width: outer.size.width, height: outer.size.height, alignment: .top)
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
        ZStack(alignment: .topTrailing) {
            Image(decorative: "FinitoWordmark")
                .resizable()
                .scaledToFit()
                .frame(width: 91, height: 40)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Finito")
            Button("Skip", action: close)
                .buttonStyle(.plain)
                .font(Theme.text(15, .semibold))
                .foregroundStyle(Theme.accent)
                .padding(.top, 12)
                .padding(.trailing, Self.inset + 2)
                .accessibilityIdentifier("onboardingSkip")
        }
        .frame(height: 40)
    }

    private func pageBody(artHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(decorative: page.art)
                .resizable()
                .scaledToFit()
                .frame(width: 364, height: artHeight)
                .padding(.top, 20)
                .accessibilityHidden(true)
            Text(page.heading)
                .font(Theme.hand(52))
                .foregroundStyle(Theme.ink)
                .frame(height: 60, alignment: .top)
                .overlay(alignment: .top) { underline }
                .padding(.top, 29)
                .accessibilityAddTraits(.isHeader)
            Text(page.detail)
                .font(Theme.text(21, .medium))
                .foregroundStyle(Theme.faded)
                .lineSpacing(3)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Self.inset + 23)
                .padding(.top, 36)
        }
        .id(page)
        .transition(.opacity)
    }

    /// The red pencil stroke under the heading.
    private var underline: some View {
        Canvas { ctx, size in
            let mid = size.width / 2
            var p = Path()
            p.move(to: CGPoint(x: mid - 36, y: 63))
            p.addQuadCurve(to: CGPoint(x: mid + 39, y: 56), control: CGPoint(x: mid, y: 52))
            let style = StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round)
            ctx.stroke(p, with: .color(Theme.accent), style: style)
            ctx.stroke(p.offsetBy(dx: 0.65, dy: 0.65), with: .color(Theme.accent.opacity(0.2)),
                       style: StrokeStyle(lineWidth: 4.2 * 0.72, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 120, height: 70)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var dots: some View {
        HStack(spacing: 10) {
            ForEach(Page.allCases, id: \.self) { p in
                ZStack {
                    if p == page {
                        Circle().fill(Theme.accent)
                    } else {
                        PencilStroke(shape: Circle(), opacity: 1, width: 0.95)
                    }
                }
                .frame(width: 9, height: 9)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(page.rawValue + 1) of \(Page.allCases.count)")
        .accessibilityIdentifier("onboardingPage")
    }

    private var buttons: some View {
        HStack(spacing: 14) {
            if let previous = page.previous {
                Button("Back") { go(to: previous) }
                    .buttonStyle(SketchButtonStyle(primary: false, height: 51))
                    .frame(width: 79)
            }
            if let following = page.following {
                Button("Next") { go(to: following) }
                    .buttonStyle(SketchButtonStyle(primary: true, height: 51))
            } else {
                Button("Get started", action: close)
                    .buttonStyle(SketchButtonStyle(primary: true, height: 51))
            }
        }
        .padding(.horizontal, Self.inset)
    }

    private func go(to page: Page) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { self.page = page }
    }
}
