import Foundation

extension FinitoStore {
    /// How often the task comes back, or nil if it doesn't.
    func repeatRule(for taskID: UUID) -> RepeatRule? {
        task(taskID)?.recurrenceID.flatMap { recurrence($0)?.rule }
    }

    /// Makes the task repeat by `rule`, changes how it repeats, or with nil stops it repeating.
    /// The task itself counts as today's copy.
    func setRepeat(_ taskID: UUID, to rule: RepeatRule?) {
        guard let task = task(taskID) else { return }
        if let rule {
            if let r = task.recurrenceID, recurrence(r) != nil {
                updateRecurrence(r) { $0.rule = rule }
            } else {
                let recurrence = Recurrence(id: UUID(), title: task.title, rule: rule, createdAt: now(), lastDay: today)
                setRecurrences(recurrences + [recurrence], linking: taskID, to: recurrence.id,
                               changes: [.save(recurrence.id), .save(taskID)])
            }
        } else if let r = task.recurrenceID {
            stopRepeating(r)
        }
    }

    /// Ends a repeat: no more copies come. Copies already on the list stay, as one-off tasks.
    func stopRepeating(_ recurrenceID: UUID) {
        let copies = tasks.filter { $0.recurrenceID == recurrenceID }.map(\.id)
        unlinkRecurrence(recurrenceID, changes: [.delete(recurrenceID)] + copies.map { .save($0) })
    }

    /// Adds today's copy of every repeat that's due, at the end of the list. Not when the last
    /// copy is still open: one is enough. Copies added on two devices share an id, so they
    /// make one task in iCloud.
    func addDueCopies() {
        var changes: [RecordChange] = []
        var added: [TaskItem] = []
        var updated = recurrences
        for i in updated.indices where updated[i].isDue(today: today, calendar: calendar) {
            let r = updated[i]
            updated[i].lastDay = today
            changes.append(.save(r.id))
            let id = r.copyID(for: today, calendar: calendar)
            guard !tasks.contains(where: { $0.recurrenceID == r.id || $0.id == id }) else { continue }
            let sortKey = (tasks.last?.sortKey ?? -1) + 1 + Double(added.count)
            added.append(TaskItem(id: id, title: r.title, createdAt: now(), sortKey: sortKey, recurrenceID: r.id))
            changes.append(.save(id))
        }
        guard !changes.isEmpty else { return }
        appendCopies(added, recurrences: updated, changes: changes)
    }
}
