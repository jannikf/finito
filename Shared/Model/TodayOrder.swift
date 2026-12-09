import Foundation

/// How Today lays out its tasks while they're being edited, the same on iPhone and Mac.
/// Plain functions of the list, so they can be tested.
enum TodayOrder {
    /// The tasks in the order shown: during a drag, the dragged task sits at its drop slot.
    static func displayed(_ tasks: [TaskItem], during drag: RowDrag?) -> [TaskItem] {
        guard let drag, let i = tasks.firstIndex(where: { $0.id == drag.id }) else { return tasks }
        var tasks = tasks
        let moving = tasks.remove(at: i)
        tasks.insert(moving, at: min(drag.to, tasks.count))
        return tasks
    }

    /// How many tasks stand above the typing row: all of them, unless Return on a task
    /// (`after`) opened the row right under it.
    static func draftSplit(in tasks: [TaskItem], after: UUID?) -> Int {
        guard let after, let i = tasks.firstIndex(where: { $0.id == after }) else { return tasks.count }
        return i + 1
    }
}

extension FinitoStore {
    /// Renames a task and says whether its title changed (an empty or identical title doesn't).
    @discardableResult
    func renameReportingChange(_ id: UUID, to title: String) -> Bool {
        let before = task(id)?.title
        rename(id, to: title)
        return task(id)?.title != before
    }

    /// Makes the task Up Next. Returns false when it already is, or is gone.
    @discardableResult
    func moveToTop(_ id: UUID) -> Bool {
        guard let from = tasks.firstIndex(where: { $0.id == id }), from > 0 else { return false }
        move(fromOffsets: IndexSet(integer: from), toOffset: 0)
        return true
    }

    /// The task that takes the keyboard when this one is removed by Backspace on its emptied
    /// title: the one above, or for the first, the one below, as an empty line goes in a note.
    func neighbour(ofRemoved id: UUID) -> UUID? {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return nil }
        if i > 0 { return tasks[i - 1].id }
        return i + 1 < tasks.count ? tasks[i + 1].id : nil
    }

    /// Moves a dragged task into the slot it was dropped in, from wherever it is now (a sync
    /// may have moved it while it was held). Returns whether anything moved.
    @discardableResult
    func commitDrop(_ drag: RowDrag) -> Bool {
        guard let from = tasks.firstIndex(where: { $0.id == drag.id }),
              let move = RowDrag.move(from: from, to: drag.to, count: tasks.count) else { return false }
        self.move(fromOffsets: move.offsets, toOffset: move.destination)
        return true
    }
}
