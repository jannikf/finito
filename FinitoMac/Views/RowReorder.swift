import SwiftUI

// The Mac's lifted slip for reordering. The drag geometry and the drop slot are shared
// (Shared/Views/RowDrag.swift).

/// The slip under the pointer. Over the top slot the paper stretches into the Up Next card
/// while the row's text fades into the card's; moved off again, it shrinks back.
struct LiftedSlip: View {
    let task: TaskItem
    let upNext: Bool
    let width: CGFloat
    @State private var rowHeight: CGFloat = 45
    @State private var cardHeight: CGFloat = 102

    var body: some View {
        let shape = SketchShape(radius: upNext ? 17 : 9)
        ZStack {
            face(upNext: false)
                .opacity(upNext ? 0 : 1)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { rowHeight = $0 }
            face(upNext: true)
                .opacity(upNext ? 1 : 0)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { cardHeight = $0 }
        }
        .frame(width: width, height: upNext ? cardHeight : rowHeight)
        .background {
            shape.fill(Theme.highlight)
                .overlay { PencilStroke(shape: shape) }
                .shadow(color: Theme.ink.opacity(0.16), radius: 8, y: 4)
        }
        .animation(.snappy(duration: 0.26), value: upNext)
    }

    /// The row or the card, at its natural height, without paper: the slip draws that.
    private func face(upNext: Bool) -> some View {
        MacTaskRow(
            task: task,
            isFirst: upNext,
            isStruck: false,
            frameBook: FrameBook(),
            editingID: .constant(nil),
            onComplete: {}, onRename: { _ in }, onDelete: {},
            lifted: true
        )
        .fixedSize(horizontal: false, vertical: true)
    }
}
