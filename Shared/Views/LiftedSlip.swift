import SwiftUI

/// The task being dragged to a new place, on iPhone and Mac. Over the top slot the paper
/// stretches into the Up Next card while the row's text fades into the card's; moved off
/// again, it shrinks back. The drag geometry and the drop slot are in RowDrag.swift.
struct LiftedSlip<Face: View>: View {
    let upNext: Bool
    let width: CGFloat
    var scale: CGFloat = 1
    /// The platform's task row drawn as the card (`true`) or a row (`false`), without paper of
    /// its own: the slip draws that.
    @ViewBuilder let face: (_ upNext: Bool) -> Face
    @State private var rowHeight: CGFloat = 45
    @State private var cardHeight: CGFloat = 102

    var body: some View {
        // As Up Next it keeps the card's own shape: its corners, its tilt and its tape, so a
        // held card only lifts, and doesn't turn into a straight box.
        let shape = SketchShape(radius: upNext ? 13 : 9)
        ZStack {
            natural(face(false))
                .opacity(upNext ? 0 : 1)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { rowHeight = $0 }
            natural(face(true))
                .opacity(upNext ? 1 : 0)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { cardHeight = $0 }
        }
        .frame(width: width, height: upNext ? cardHeight : rowHeight)
        .background {
            shape.fill(Theme.highlight)
                .overlay { PencilStroke(shape: shape) }
                .rotationEffect(.degrees(upNext ? 1 : 0))
                .shadow(color: Theme.shadow.opacity(0.16), radius: 8, y: 4)
        }
        .overlay(alignment: .topLeading) {
            NotebookTape()
                .offset(x: 27, y: -8)
                .opacity(upNext ? 1 : 0)
        }
        .scaleEffect(scale)
        .animation(.snappy(duration: 0.26), value: upNext)
    }

    /// At its natural height.
    private func natural(_ view: Face) -> some View {
        view.fixedSize(horizontal: false, vertical: true)
    }
}
