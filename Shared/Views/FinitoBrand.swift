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

struct FinitoClearedArt: View {
    let celebrationID: UUID?
    let width: CGFloat
    let height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = true

    var body: some View {
        Image(decorative: celebrationID == nil ? "GazzaSatisfied" : "FinitoListComplete")
            .resizable()
            .scaledToFit()
            .frame(width: width, height: height)
            .scaleEffect(settled || reduceMotion ? 1 : 0.91, anchor: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task(id: celebrationID) {
                guard celebrationID != nil, !reduceMotion else {
                    settled = true
                    return
                }
                settled = false
                await Task.yield()
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.36, dampingFraction: 0.55)) { settled = true }
            }
    }
}
