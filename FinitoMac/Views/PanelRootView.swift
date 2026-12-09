import SwiftUI

/// The panel's root: Today, or one of the pages pushed over it.
struct PanelRootView: View {
    @Environment(PanelModel.self) private var model
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ZStack {
            if model.route == .focus {
                FocusView(timer: .shared, onHide: { model.route = nil }, onFinished: finishFocused, compact: true)
                    .padding(.top, 14)
                    .transition(.move(edge: .bottom))
            } else if let route = model.route {
                MacSubpage(route: route)
                    .transition(.move(edge: .trailing))
            } else {
                MacTodayView()
                    .transition(.move(edge: .leading))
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
