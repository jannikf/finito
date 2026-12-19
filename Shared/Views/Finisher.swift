import SwiftUI

/// Finishing tasks on Today, the same on iPhone and Mac: the tick and strike-through, the
/// drop to Done at the foot of the list, bringing one back, and Gazza's celebration once the
/// list is clear.
@MainActor
@Observable
final class Finisher {
    let gazza = GazzaDirector(remembering: .standard)

    /// Where each row is, for tiles to fly from, and where the Completed icon is, for them to land.
    /// Not observed: rows report their frames as they move, and that mustn't redraw anything.
    @ObservationIgnored let frameBook = FrameBook()
    @ObservationIgnored let completedFrame = FrameBox()
    /// Where the bin in Today's corner is, for deleted tasks to fall into.
    @ObservationIgnored let trashFrame = FrameBox()
    /// Whether Today is on screen. Celebrations only start while it is.
    @ObservationIgnored var isShowingToday = false

    /// Ticked rows, filed once their strike-through has been drawn.
    private(set) var striking: Set<UUID> = []
    private(set) var flights: [CompletionFlight] = []
    /// Bumped as each check lands, for the count’s bounce.
    private(set) var landings = 0
    /// Deleted tasks falling into the bin.
    private(set) var binFlights: [BinFlight] = []
    /// Bumped as each one lands, for the bin's bounce.
    private(set) var binLandings = 0
    /// The last finished task, for ⌘Z.
    var receipt: FileReceipt? {
        didSet { if receipt != nil { removed = nil; postponed = nil } }
    }
    /// The last removed task, while its Undo slip shows. One slip at a time: the latest.
    var removed: TaskItem? {
        didSet { if removed != nil { receipt = nil; postponed = nil } }
    }
    /// The last postponed task as it was on Today, and until when, while its Undo slip shows.
    var postponed: (task: TaskItem, until: Postpone)? {
        didSet { if postponed != nil { receipt = nil; removed = nil } }
    }
    /// Where the removed task went in the trash, so Undo can take it out again.
    @ObservationIgnored private var removedTrashID: UUID?
    private(set) var celebration = FinitoCompletion()

    /// Today's count, leaving out tiles still in the air.
    /// Gazza's reaction to something done on Today, given how the day stands now.
    func react(_ event: GazzaDirector.Event, in store: FinitoStore) {
        gazza.respond(to: event, open: store.tasks.count, done: store.filedToday.count)
    }

    /// A live reaction, or a quiet pose for the current workload.
    func reaction(in store: FinitoStore, drafting: Bool) -> GazzaReaction {
        gazza.reaction ?? gazza.resting(open: store.tasks.count, completed: store.filedToday.count, drafting: drafting)
    }

    func doneShown(in store: FinitoStore) -> Int {
        let today = store.filedToday
        guard !flights.isEmpty else { return today.count }
        let moving = Set(flights.map(\.id))
        return today.count(where: { !moving.contains($0.id) })
    }

    /// Everything open is done, and every tile has landed.
    func isCleared(_ store: FinitoStore) -> Bool {
        store.tasks.isEmpty && flights.isEmpty && !store.filedToday.isEmpty
    }

    // MARK: Finishing

    /// Ticks the task, strikes it through, then files it: it drops to Done.
    func complete(_ task: TaskItem, in store: FinitoStore, reduceMotion: Bool) {
        guard !striking.contains(task.id) else { return }
        FinitoFeedback.shared.prepare()
        if reduceMotion {
            file(task, in: store)
            return
        }
        withAnimation(.easeOut(duration: 0.28)) {
            _ = striking.insert(task.id)
        } completion: {
            withAnimation(.snappy(duration: 0.25)) { self.file(task, in: store) }
        }
    }

    private func file(_ task: TaskItem, in store: FinitoStore) {
        frameBook.frames[task.id] = nil
        guard let receipt = store.file(task.id) else { striking.remove(task.id); return }
        // Still struck while its row leaves the list: taken out of `striking` now, the row
        // turned back into an open task for its last frames, and blinked.
        let id = task.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.striking.remove(id) }
        self.receipt = receipt
        if isShowingToday { react(.completed, in: store) }
        if isShowingToday {
            celebration.filed(receipt.filedID, cleared: store.tasks.isEmpty)
        }
        landed(receipt.filedID, in: store)
    }

    /// A task tapped in Done goes back at the end of the list, never straight to Up Next
    /// (unless the list is empty). A reminder is reopened in Reminders too.
    func bringBack(_ item: FiledItem, in store: FinitoStore) {
        striking.remove(item.id)
        withAnimation(.snappy) {
            store.reopen(item.id)
            if receipt?.filedID == item.id { receipt = nil }
            react(.undone, in: store)
            celebration.reopened()
        }
    }

    /// A check is in: the count bounces, and a cleared list plays its sound and may celebrate.
    func landed(_ id: UUID, in store: FinitoStore) {
        flights.removeAll { $0.id == id }
        landings += 1
        if isShowingToday {
            withAnimation(.easeInOut(duration: 0.25)) {
                celebration.landed(flightsFinished: flights.isEmpty, today: store.filedToday,
                                   hasOpenTasks: !store.tasks.isEmpty)
            }
        }
        FinitoFeedback.shared.landed(listDone: flights.isEmpty && store.tasks.isEmpty)
    }

    // MARK: Removing

    /// Takes the task off the list, with an Undo slip to bring it back. With `flies`, the task
    /// falls into the bin on its way out (when the bin is on screen to catch it).
    func remove(_ task: TaskItem, in store: FinitoStore, animation: Animation? = .snappy, flies: Bool = false) {
        guard let current = store.task(task.id) else { return }
        let from = frameBook.frames.removeValue(forKey: task.id)
        let large = store.tasks.first?.id == task.id
        withAnimation(animation) {
            removedTrashID = store.delete(task.id)
            removed = current
        }
        if flies, let from, !trashFrame.frame.isEmpty {
            binFlights.append(BinFlight(id: UUID(), title: current.title, large: large,
                                        from: from, to: trashFrame.frame))
        }
        react(.removed, in: store)
    }

    /// A deleted task is in the bin: it fills, and bounces.
    func binLanded(_ id: UUID) {
        binFlights.removeAll { $0.id == id }
        binLandings += 1
    }

    /// How many deleted tasks the bin shows, leaving out those still falling.
    func trashShown(in store: FinitoStore) -> Int {
        max(0, store.trashed.count - binFlights.count)
    }

    // MARK: Postponing

    /// Takes the task off Today until tomorrow or next Monday, with an Undo slip that puts it
    /// back where it was.
    func postpone(_ task: TaskItem, _ until: Postpone, in store: FinitoStore, animation: Animation? = .snappy) {
        guard let current = store.task(task.id) else { return }
        let plan = until.plan(calendar: store.calendar, today: store.today)
        frameBook.frames.removeValue(forKey: task.id)
        withAnimation(animation) {
            store.setPlan(task.id, to: plan)
            if store.laterTask(task.id) != nil { postponed = (current, until) }
        }
        react(.removed, in: store)
    }

    func undoPostponing(in store: FinitoStore) {
        guard let postponed else { return }
        withAnimation(.snappy) {
            store.unplan(postponed.task)
            self.postponed = nil
        }
        react(.undone, in: store)
    }

    func undoRemoval(in store: FinitoStore) {
        guard let task = removed else { return }
        withAnimation(.snappy) {
            store.restore(task, trashID: removedTrashID)
            removed = nil
            removedTrashID = nil
        }
        react(.undone, in: store)
    }

    /// ⌘Z, or the slip's Undo: whichever slip is showing.
    func undoLatest(in store: FinitoStore) {
        if removed != nil { undoRemoval(in: store) }
        else if postponed != nil { undoPostponing(in: store) }
        else if let receipt { undo(receipt, in: store) }
    }

    func undo(_ receipt: FileReceipt, in store: FinitoStore) {
        withAnimation(.snappy) {
            flights.removeAll { $0.id == receipt.filedID }
            store.undo(receipt)
            react(.undone, in: store)
            celebration.reopened()
            self.receipt = nil
        }
    }

    /// A task came back or Today went out of view: no celebration is due.
    func resetCelebration() {
        celebration = FinitoCompletion()
    }
}

extension View {
    /// Gazza goes back to a quiet pose 8 seconds after his last reaction.
    func gazzaSettles(_ gazza: GazzaDirector) -> some View {
        task(id: gazza.revision) {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            gazza.settle()
        }
    }

    /// Keeps a `Finisher` in step with Today: whether it's on screen, a new day, and tasks
    /// coming back onto an empty list.
    func finishing(_ finisher: Finisher, store: FinitoStore, showingToday: Bool) -> some View {
        onAppear { finisher.isShowingToday = showingToday }
            .onChange(of: showingToday) { _, visible in
                finisher.isShowingToday = visible
                if !visible {
                    finisher.resetCelebration()
                    finisher.gazza.settle()
                }
            }
            .onChange(of: store.today) { _, _ in
                finisher.resetCelebration()
                finisher.gazza.settle()
            }
            .onChange(of: store.tasks.isEmpty) { _, empty in
                if !empty { finisher.resetCelebration() }
            }
            .onDisappear {
                finisher.resetCelebration()
                finisher.gazza.settle()
            }
    }
}

/// Checks in flight to Completed, and deleted tasks falling into the bin, drawn over the whole screen.
struct FlightLayer: View {
    let finisher: Finisher
    let store: FinitoStore

    var body: some View {
        GeometryReader { geometry in
            let origin = geometry.frame(in: .global).origin
            ForEach(finisher.flights) { flight in
                FlyingCheckView(flight: flight.offsetBy(dx: -origin.x, dy: -origin.y)) {
                    guard finisher.flights.contains(where: { $0.id == flight.id }) else { return }
                    finisher.landed(flight.id, in: store)
                }
            }
            ForEach(finisher.binFlights) { flight in
                FallingSlipView(flight: flight.offsetBy(dx: -origin.x, dy: -origin.y)) {
                    finisher.binLanded(flight.id)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// How long the Undo slip stays: four seconds, or twelve under VoiceOver, which needs the
/// time to reach it. Reminders waits this long before it hears of a tick.
@MainActor
enum UndoWindow {
    static var seconds: TimeInterval { voiceOverOn ? 12 : 4 }

    static var voiceOverOn: Bool {
        #if os(macOS)
        NSWorkspace.shared.isVoiceOverEnabled
        #else
        UIAccessibility.isVoiceOverRunning
        #endif
    }
}

/// The Undo slip at the top of Today, for a few seconds after a task is removed. A finished
/// task needs none: it waits in Done, where a tap brings it back.
struct UndoSlip: View {
    let finisher: Finisher
    let store: FinitoStore
    var inset: CGFloat
    var hidden = false

    /// UI tests pass -FinitoHoldUndo so the slip waits for them rather than the clock: on a
    /// loaded CI simulator, finding the button alone can take longer than four seconds.
    private static let dismissesItself = !Launch.has(.holdUndo)

    var body: some View {
        if let slip, !hidden {
            UndoToast(title: slip.title, verb: slip.verb, message: slip.message) { finisher.undoLatest(in: store) }
                #if os(macOS)
                .help("Undo (⌘Z)")
                #endif
                .padding(.horizontal, inset)
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: slip.id) {
                    // The task has left the list: say so, and where to undo it.
                    Announce.say(slip.message.map { String(localized: "\(slip.title): \($0). Undo is at the top.") }
                                 ?? String(localized: "\(slip.verb) \(slip.title). Undo is at the top."))
                    guard Self.dismissesItself else { return }
                    try? await Task.sleep(for: .seconds(UndoWindow.seconds))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        finisher.receipt = nil
                        finisher.removed = nil
                        finisher.postponed = nil
                    }
                }
        }
    }

    private var slip: (id: UUID, title: String, verb: String, message: String?)? {
        if let removed = finisher.removed { return (removed.id, removed.title, String(localized: "Deleted"), nil) }
        if let postponed = finisher.postponed {
            return (postponed.task.id, postponed.task.title, "", postponed.until.done)
        }
        return nil
    }
}
