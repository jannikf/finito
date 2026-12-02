import SwiftUI

/// Finishing tasks on Today, the same on iPhone and Mac: the tick and strike-through, the
/// tile's flight to the tray, the Undo slip, and Gazza's celebration once the list is clear.
@MainActor
@Observable
final class Finisher {
    /// Where each row is, for tiles to fly from, and where the tray icon is, for them to land.
    /// Not observed: rows report their frames as they move, and that mustn't redraw anything.
    @ObservationIgnored let frameBook = FrameBook()
    @ObservationIgnored let trayFrame = FrameBox()
    /// Whether Today is on screen. Celebrations only start while it is.
    @ObservationIgnored var isShowingToday = false

    /// Ticked rows, filed once their strike-through has been drawn.
    private(set) var striking: Set<UUID> = []
    private(set) var flights: [TileFlight] = []
    /// Bumped as each tile lands, for the tray's bounce.
    private(set) var landings = 0
    /// The last finished task, while its Undo slip shows.
    var receipt: FileReceipt?
    private(set) var celebration = FinitoCompletion()

    /// Today's count, leaving out tiles still in the air.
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

    /// Ticks the task, strikes it through, then files it and sends its tile to the tray.
    func complete(_ task: TaskItem, in store: FinitoStore, reduceMotion: Bool) {
        guard !striking.contains(task.id) else { return }
        FinitoFeedback.shared.prepare()
        if reduceMotion {
            file(task, in: store, animated: false)
            return
        }
        withAnimation(.easeOut(duration: 0.28)) {
            _ = striking.insert(task.id)
        } completion: {
            withAnimation(.snappy(duration: 0.25)) { self.file(task, in: store, animated: true) }
        }
    }

    private func file(_ task: TaskItem, in store: FinitoStore, animated: Bool) {
        let from = frameBook.frames.removeValue(forKey: task.id)
        striking.remove(task.id)
        guard let receipt = store.file(task.id) else { return }
        self.receipt = receipt
        if isShowingToday {
            celebration.filed(receipt.filedID, cleared: store.tasks.isEmpty)
        }
        if animated, let from, !trayFrame.frame.isEmpty {
            flights.append(TileFlight(id: receipt.filedID, title: task.title,
                                      from: from, to: TrayButton.target(in: trayFrame.frame)))
        } else {
            landed(receipt.filedID, in: store)
        }
    }

    /// A tile is in: the tray bounces and clicks, and a cleared list may celebrate.
    func landed(_ id: UUID, in store: FinitoStore) {
        flights.removeAll { $0.id == id }
        landings += 1
        if isShowingToday {
            withAnimation(.easeInOut(duration: 0.25)) {
                celebration.landed(flightsFinished: flights.isEmpty, today: store.filedToday,
                                   hasOpenTasks: !store.tasks.isEmpty)
            }
        }
        FinitoFeedback.shared.landed()
    }

    func undo(_ receipt: FileReceipt, in store: FinitoStore) {
        withAnimation(.snappy) {
            flights.removeAll { $0.id == receipt.filedID }
            store.undo(receipt)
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
    /// Keeps a `Finisher` in step with Today: whether it's on screen, a new day, and tasks
    /// coming back onto an empty list.
    func finishing(_ finisher: Finisher, store: FinitoStore, showingToday: Bool) -> some View {
        onAppear { finisher.isShowingToday = showingToday }
            .onChange(of: showingToday) { _, visible in
                finisher.isShowingToday = visible
                if !visible { finisher.resetCelebration() }
            }
            .onChange(of: store.today) { _, _ in finisher.resetCelebration() }
            .onChange(of: store.tasks.isEmpty) { _, empty in
                if !empty { finisher.resetCelebration() }
            }
            .onDisappear { finisher.resetCelebration() }
    }
}

/// Tiles in flight to the tray, drawn over the whole screen.
struct FlightLayer: View {
    let finisher: Finisher
    let store: FinitoStore

    var body: some View {
        GeometryReader { geometry in
            let origin = geometry.frame(in: .global).origin
            ForEach(finisher.flights) { flight in
                FlyingTileView(flight: flight.offsetBy(dx: -origin.x, dy: -origin.y)) {
                    guard finisher.flights.contains(where: { $0.id == flight.id }) else { return }
                    finisher.landed(flight.id, in: store)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The Undo slip at the top of Today, for four seconds after a task is finished.
struct UndoSlip: View {
    let finisher: Finisher
    let store: FinitoStore
    var inset: CGFloat
    var hidden = false

    var body: some View {
        if let receipt = finisher.receipt, !hidden {
            UndoToast(title: receipt.task.title) { finisher.undo(receipt, in: store) }
                #if os(macOS)
                .help("Undo (⌘Z)")
                #endif
                .padding(.horizontal, inset)
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: receipt.filedID) {
                    try? await Task.sleep(for: .seconds(4))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.2)) { finisher.receipt = nil }
                }
        }
    }
}
