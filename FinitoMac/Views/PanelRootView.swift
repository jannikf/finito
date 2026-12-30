import SwiftUI

/// The panel's root: Today, or one of the pages pushed over it. Later comes up from the bottom
/// as a sheet, with Today still behind it.
struct PanelRootView: View {
    @Environment(PanelModel.self) private var model
    @Environment(FinitoStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if model.route == .focus {
                FocusView(timer: .shared, onHide: { model.route = nil }, onFinished: finishFocused, compact: true)
                    .padding(.top, 14)
                    .transition(.move(edge: .bottom))
            } else if let route = model.route, route != .later {
                MacSubpage(route: route)
                    .transition(.move(edge: .trailing))
            } else {
                MacTodayView()
                    .accessibilityHidden(model.route == .later)
                    .transition(.move(edge: .leading))
            }
            if model.route == .later {
                Color.black.opacity(0.28)
                    .contentShape(Rectangle())
                    .onTapGesture { model.route = nil }
                    .accessibilityHidden(true)
                    .transition(.opacity)
                MacLaterSheet { model.route = nil }
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
            }
        }
        .animation(.snappy(duration: 0.22), value: model.route)
        .font(Theme.text(14, .regular))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { SketchPaper() }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16, style: .continuous))
        .overlay {
            PencilStroke(shape: UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16, style: .continuous),
                         opacity: 0.77)
                .padding(1.5)
        }
        .endsFocusWhenGone(store)

        .onExitCommand {
            if model.route != nil { model.route = nil } else { model.close() }
        }
    }

    /// Finished from the focus timer: back to Today, which ticks it off as usual.
    private func finishFocused(_ id: UUID) {
        model.finishOnReturn = id
        model.route = nil
    }
}
