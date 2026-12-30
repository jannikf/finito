import SwiftUI

/// The tasks planned for later, in a sheet that comes up from the panel's foot over Today, as
/// on the iPhone. As tall as its tasks need, up to a strip of Today left at the top; then it
/// scrolls. Done, Esc, a click on Today or a drag down closes it.
struct MacLaterSheet: View {
    let onClose: () -> Void
    @Environment(PanelModel.self) private var model
    @Environment(FinitoStore.self) private var store
    @State private var listHeight: CGFloat = 0
    /// How far it's being dragged down.
    @State private var dragged: CGFloat = 0

    private static let inset: CGFloat = 28
    /// Today left showing above the tallest sheet.
    private static let strip: CGFloat = 84
    private static let shape = UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18, style: .continuous)

    var body: some View {
        VStack(spacing: 0) {
            // Keeps the strip clear however long the list is; clicks there reach Today's shade.
            Color.clear.frame(height: Self.strip).allowsHitTesting(false)
            Spacer(minLength: 0).allowsHitTesting(false)
            sheet
        }
        .offset(y: dragged)
        // The last one brought to today or deleted: nothing left to show.
        .onChange(of: store.later.isEmpty) { _, empty in if empty { onClose() } }
    }

    private var sheet: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LaterList(onMoved: { Announce.say($0) }, onChoosing: { model.holdOpen = $0 })
                    .padding(.horizontal, Self.inset)
                    .padding(.top, 14)
                    .padding(.bottom, 28)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { listHeight = $0 }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: max(listHeight, 160))
        }
        .background { SketchPaper().clipShape(Self.shape) }
        .overlay { PencilStroke(shape: Self.shape, opacity: 0.6).allowsHitTesting(false) }
        .compositingGroup()
        .shadow(color: .black.opacity(0.18), radius: 14, y: -3)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("laterSheet")
    }

    private var header: some View {
        VStack(spacing: 8) {
            Capsule()
                .fill(Theme.faded.opacity(0.45))
                .frame(width: 38, height: 5)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline) {
                NotebookTitle(title: String(localized: "Later"), size: 28)
                Spacer()
                Button("Done", action: onClose)
                    .buttonStyle(.plain)
                    .font(Theme.text(15, .semibold))
                    .foregroundStyle(Theme.doneText)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                    // ⌘[ goes back, as from the other pages.
                    .keyboardShortcut("[", modifiers: .command)
                    .accessibilityIdentifier("laterDone")
            }
        }
        .padding(.horizontal, Self.inset)
        .padding(.top, 10)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .onChanged { dragged = max(0, $0.translation.height) }
                .onEnded { drag in
                    if drag.translation.height > 80 || drag.predictedEndTranslation.height > 220 {
                        onClose()
                    } else {
                        withAnimation(.snappy(duration: 0.2)) { dragged = 0 }
                    }
                }
        )
    }
}
