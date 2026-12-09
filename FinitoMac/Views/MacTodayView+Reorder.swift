import AppKit
import SwiftUI

// Dragging a task to a new place.

extension MacTodayView {
    // MARK: Reordering

    static let stackSpace = "taskStack"

    /// The tasks in the order shown: during a drag, the dragged task sits at its drop position.
    var displayedTasks: [TaskItem] { TodayOrder.displayed(store.tasks, during: drag) }

    /// The task suggested for Up Next, if suggestions are on; none while typing or dragging.
    var upNextHint: UpNextAdvisor.Suggestion? {
        guard editingID == nil, !drafting, drag == nil else { return nil }
        return UpNextHints.suggestion(on: suggestsUpNext, tasks: displayedTasks, now: hintClock, calendar: store.calendar)
    }

    func startInStack(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - stackOrigin.x, y: point.y - stackOrigin.y)
    }

    var reorderGesture: some Gesture {
        // Measured against the panel, not the list: the list can change height as rows swap
        // places, and the pointer's distance mustn't change with it.
        DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.scrollSpace))
            .updating($reordering) { _, active, _ in active = true }
            .onChanged { value in
                if drag == nil {
                    // The task under the pointer where the drag began; none on the add row.
                    guard editingID == nil,
                          let from = store.tasks.firstIndex(where: {
                              rowFrames[$0.id]?.contains(startInStack(value.startLocation)) == true
                          }),
                          !finisher.striking.contains(store.tasks[from].id),
                          let row = rowFrames[store.tasks[from].id],
                          // Holding the circle finishes the task; only the rest of the row
                          // picks it up.
                          startInStack(value.startLocation).x > row.minX + 47 else { return }
                    drag = RowDrag(id: store.tasks[from].id, from: from, frames: rowFrames,
                                   stackTop: stackOrigin.y)
                }
                guard var current = drag, !current.settling else { return }
                if current.track(value.translation.height, order: store.tasks.map(\.id)) {
                    withAnimation(.snappy(duration: 0.2)) { drag = current }
                } else {
                    drag = current
                }
            }
    }

    /// Settle the lifted row into the placeholder, then commit the move.
    func finishDrag() {
        guard var current = drag, !current.settling else { return }

        current.settle(into: rowFrames[current.id], stackTop: stackOrigin.y)
        withAnimation(.snappy(duration: 0.18)) {
            drag = current
        } completion: {
            var noAnimation = Transaction()
            noAnimation.disablesAnimations = true
            withTransaction(noAnimation) {
                if store.commitDrop(current) { finisher.react(.reordered, in: store) }
                drag = nil
            }
        }
    }

    /// The dragged task, following the pointer: a Limone slip with a grip, as in the sketch.
    /// Over the top slot it grows into the Up Next card, to show where it will land.
    @ViewBuilder
    var liftedRow: some View {
        if let drag, let task = store.tasks.first(where: { $0.id == drag.id }),
           let start = drag.frames[drag.id] {
            LiftedSlip(upNext: drag.to == 0, width: start.width) { upNext in
                MacTaskRow(task: task, isFirst: upNext, isStruck: false, frameBook: FrameBook(),
                           editingID: .constant(nil), onComplete: {}, onRename: { _ in }, onDelete: {},
                           lifted: true, repeats: store.repeatRule(for: task.id) != nil)
            }
                // Centred on the pointer's track, so it grows and shrinks about the middle.
                // Stays inside the list.
                .position(x: start.midX, y: max(start.height / 2, drag.centre(stackTop: stackOrigin.y)))
                .allowsHitTesting(false)
                .transition(.identity)
        }
    }
}
