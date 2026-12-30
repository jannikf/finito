import SwiftUI

// Reordering Today's tasks by dragging, on iPhone and Mac: the drop slot under the finger or
// pointer, and the dashed slot the task will land in. Each app draws its own lifted slip.

/// A task being dragged to a new place in the list. Plain geometry, so it can be tested.
struct RowDrag {
    let id: UUID
    /// Row frames, in the list's space, when the drag began. The drop slot is worked out
    /// against these, so the list making room for the placeholder can't move the target.
    let frames: [UUID: CGRect]
    /// The list's top in the panel when the drag began.
    let stackTop: CGFloat
    /// How far the pointer has moved, in the panel's space.
    var translation: CGFloat = 0
    /// The slot it would land in now; where it was to begin with.
    var to: Int
    /// Let go: gliding into its slot, deaf to the pointer.
    var settling = false

    /// Past a line by this much before the slot changes, so a hand resting on one doesn't
    /// flip the slot (and the slip's size) back and forth.
    static let deadZone: CGFloat = 10
    /// On the tall Up Next card the line sits this far above its bottom edge, so the slip
    /// takes the top spot as soon as it's over the card rather than past its middle.
    static let upNextLine: CGFloat = 12

    init(id: UUID, from: Int, frames: [UUID: CGRect], stackTop: CGFloat) {
        self.id = id
        self.frames = frames
        self.stackTop = stackTop
        self.to = from
    }

    /// Follows the pointer. `order` is the tasks' ids as stored, Up Next first.
    /// `keepsUpNext`: the list is still scrolling up to Up Next, so its place isn't free yet.
    /// Returns whether the drop slot changed.
    mutating func track(_ translation: CGFloat, order: [UUID], keepsUpNext: Bool = false) -> Bool {
        self.translation = translation
        guard let start = frames[id] else { return false }
        let middle = start.midY + translation
        let lines = order.filter { $0 != id }.map { other -> CGFloat in
            guard let frame = frames[other] else { return .infinity }
            return other == order.first ? frame.maxY - Self.upNextLine : frame.midY
        }
        func slot(at y: CGFloat) -> Int { lines.count { $0 < y } }
        let stays = (slot(at: middle - Self.deadZone)...slot(at: middle + Self.deadZone)).contains(to)
        let new = stays ? to : max(slot(at: middle), keepsUpNext && to > 0 ? 1 : 0)
        defer { to = new }
        return new != to
    }

    /// Where the slip's middle is drawn, in the list's space, given where the list is now.
    func centre(stackTop now: CGFloat) -> CGFloat {
        (frames[id]?.midY ?? 0) + translation - (now - stackTop)
    }

    /// Let go: aims the slip at its slot (`slot`, in the list's space as it is now).
    mutating func settle(into slot: CGRect?, stackTop now: CGFloat) {
        settling = true
        guard let start = frames[id], let slot else { return }
        translation = slot.midY - start.midY + (now - stackTop)
    }

    /// The `move(fromOffsets:toOffset:)` arguments that put the task at `index` into slot
    /// `to` of a list of `count`; nil when it's already there.
    static func move(from index: Int, to: Int, count: Int) -> (offsets: IndexSet, destination: Int)? {
        let to = min(max(to, 0), count - 1)
        guard to != index else { return nil }
        return (IndexSet(integer: index), to > index ? to + 1 : to)
    }
}

/// Each row's frame in the list, for working out drop slots.
struct RowFramesKey: PreferenceKey {
    static let defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Marks where a dragged task will land: a dashed pencil slot.
struct DropPlaceholder: View {
    var body: some View {
        SketchShape(radius: 9)
            .stroke(Theme.accent.opacity(0.55), style: StrokeStyle(lineWidth: 1.3, dash: [5, 4]))
            .background { SketchShape(radius: 9).fill(Theme.accent.opacity(0.05)) }
    }
}
