import SwiftUI
import UIKit

let sketchInset: CGFloat = 23
/// The least room over a page's wordmark, where the status bar runs down the side instead.
let pageTopRoom: CGFloat = 34

extension EnvironmentValues {
    /// Set where the page is already placed under `pageTopRoom`: Today's pager does that itself.
    @Entry var pageTopIsSet = false
}

struct SketchPage<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    var backTitle: LocalizedStringKey = "Back"
    var trailing: (title: String, action: () -> Void)? = nil
    var headerID: String? = nil
    var showsWordmark = true
    /// The title scrolls with the content, which sets it itself, so only the wordmark row
    /// stays put over the fade.
    var titleScrolls = false
    @ViewBuilder var content: () -> Content

    @Environment(\.pageTopIsSet) private var pageTopIsSet
    @State private var safeTop: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            SketchNavHeader(title: title, subtitle: subtitle, back: back, backTitle: backTitle, trailing: trailing,
                            showsWordmark: showsWordmark, wordmarkSize: CGSize(width: 129, height: 52), showsTitle: !titleScrolls,
                            titleGap: 17 + SketchNavHeader.titleDrop)
                // As on Today: at least `pageTopRoom` above, where the status bar isn't up top.
                .padding(.top, 7 + (pageTopIsSet ? 0 : max(0, pageTopRoom - safeTop)))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(headerID ?? "")
                // With the title scrolling, the header ends a fade's height under the wordmark.
                .padding(.bottom, titleScrolls ? HeaderFade.underWordmark - 6 : 0)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .fadesUnderHeader(height: titleScrolls ? HeaderFade.underWordmark : HeaderFade.belowRule,
                                  overlap: titleScrolls ? nil : HeaderFade.underRule)
                // As on Today, the content scrolls on to the screen's foot, fading on the way.
                .ignoresSafeArea(.container, edges: .bottom)
        }
        .background { SketchPaper().ignoresSafeArea() }
        .onGeometryChange(for: CGFloat.self, of: { $0.safeAreaInsets.top }) { safeTop = $0 }
        .toolbar(.hidden, for: .navigationBar)
    }
}
