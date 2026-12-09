import SwiftUI

/// The tasks planned for later, from the link at the foot of Today.
struct LaterSheet: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    NotebookTitle(title: String(localized: "Later"), size: 30)
                    Spacer()
                    Button("Done") { dismiss() }
                        .buttonStyle(.plain)
                        .font(Theme.text(16, .semibold))
                        .foregroundStyle(Theme.doneText)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("laterDone")
                }
                LaterList { Announce.say($0) }
            }
            .padding(.horizontal, sketchInset)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { SketchPaper().ignoresSafeArea() }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // The last one brought to today: nothing left to show.
        .onChange(of: store.later.isEmpty) { _, empty in if empty { dismiss() } }
    }
}
