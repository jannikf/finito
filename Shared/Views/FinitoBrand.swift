import SwiftUI

/// Tracks live feedback from local filing. History and CloudKit never start a celebration.
struct FinitoCompletion {
    /// The task whose filing emptied the list, until every tile in flight has landed.
    private var pendingClear: UUID?
    /// The cleared-list celebration that's playing, if any.
    private(set) var clearID: UUID?

    mutating func filed(_ id: UUID, cleared: Bool) {
        if cleared { pendingClear = id }
    }

    /// Celebrates once the last tile is in, if the list is still clear and the task still filed.
    mutating func landed(flightsFinished: Bool, today: [FiledItem], hasOpenTasks: Bool) {
        guard let pending = pendingClear, flightsFinished else { return }
        pendingClear = nil
        if !hasOpenTasks && today.contains(where: { $0.id == pending }) { clearID = pending }
    }

    /// A task came back (added or undone): no celebration.
    mutating func reopened() {
        pendingClear = nil
        clearID = nil
    }
}
