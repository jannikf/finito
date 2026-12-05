import SwiftUI
import UIKit

let sketchInset: CGFloat = 23

struct SketchPage<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    var backTitle: LocalizedStringKey = "Back"
    var trailing: (title: String, action: () -> Void)? = nil
    var headerID: String? = nil
    var showsWordmark = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            SketchNavHeader(title: title, subtitle: subtitle, back: back, backTitle: backTitle, trailing: trailing,
                            showsWordmark: showsWordmark)
                .padding(.top, 7)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(headerID ?? "")
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .fadesUnderHeader()
        }
        .background { SketchPaper().ignoresSafeArea() }
        .toolbar(.hidden, for: .navigationBar)
    }
}
