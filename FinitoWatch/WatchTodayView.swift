import SwiftUI
import WatchKit

/// Today: Up Next on its taped paper card with Gazza standing on it, the rest under it on ruled
/// lines, as in the iPhone's notebook (always dark on the wrist). A tap on a circle ticks the
/// task; it's filed a moment later, so a second tap in that moment takes it back.
struct WatchTodayView: View {
    let sync: CloudSync?
    @Environment(FinitoStore.self) private var store
    /// Ticked, waiting to be filed.
    @State private var ticked: Set<UUID> = []
    @State private var pending: [UUID: Task<Void, Never>] = [:]

    static let undoWindow: Duration = .seconds(1.2)

    var body: some View {
        NavigationStack {
            Group {
                if let first = store.tasks.first {
                    list(first: first)
                } else {
                    allDone
                }
            }
            .containerBackground(Theme.paper, for: .navigation)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Image(decorative: "FinitoWordmark")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 24)
                        .accessibilityElement()
                        .accessibilityLabel("Finito")
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
        .tint(Theme.accent)
    }

    private func list(first: TaskItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                upNextCard(first)
                    // Room for Gazza standing on the card.
                    .padding(.top, 40)
                let rest = Array(store.tasks.dropFirst())
                if !rest.isEmpty {
                    Text(rest.count == 1 ? "1 more after it" : "\(rest.count) more after it")
                        .font(Theme.hand(17))
                        .foregroundStyle(Theme.faded)
                        .padding(.leading, 4)
                        .padding(.top, 10)
                    ForEach(rest) { task in
                        row(task, ruled: task.id != rest.last?.id)
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func upNextCard(_ task: TaskItem) -> some View {
        let done = ticked.contains(task.id)
        return Button { toggle(task) } label: {
            HStack(alignment: .center, spacing: 8) {
                check(done, size: 24)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Up Next")
                        .font(Theme.text(12, .medium).italic())
                        .foregroundStyle(Theme.faded)
                    Text(task.title)
                        .font(Theme.text(17, .semibold))
                        .foregroundStyle(Theme.ink)
                        .strikethrough(done, color: Theme.ink.opacity(0.6))
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 10)
            .padding(.trailing, 8)
            .padding(.vertical, 11)
            .notebookCard(tapeRoll: task.id)
            .overlay(alignment: .topTrailing) {
                Image(decorative: "GazzaToday")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 66)
                    .offset(x: -6, y: -47)
                    .allowsHitTesting(false)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done ? String(localized: "\(task.title), done") : task.title)
        .accessibilityValue("Up next")
        .accessibilityHint(done ? "Tap to undo" : "Tap to finish")
    }

    private func row(_ task: TaskItem, ruled: Bool) -> some View {
        let done = ticked.contains(task.id)
        return Button { toggle(task) } label: {
            HStack(spacing: 8) {
                check(done, size: 19)
                Text(task.title)
                    .font(Theme.text(15))
                    .foregroundStyle(done ? Theme.faded : Theme.ink)
                    .strikethrough(done, color: Theme.ink.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 9)
            .padding(.leading, 12)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if ruled {
                    Rectangle().fill(Theme.rule).frame(height: 1).padding(.leading, 39)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done ? String(localized: "\(task.title), done") : task.title)
        .accessibilityHint(done ? "Tap to undo" : "Tap to finish")
    }

    /// The pencilled circle that fills with butter and draws its tick, as on the iPhone.
    private func check(_ done: Bool, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Theme.butter)
                .frame(width: size, height: size)
                .scaleEffect(done ? 1 : 0)
                .animation(.spring(response: 0.28, dampingFraction: 0.5), value: done)
            PencilStroke(shape: Circle(), color: Theme.ink, opacity: 1, width: 1.4)
                .frame(width: size, height: size)
            SketchTick(size: size * 0.66, progress: done ? 1 : 0)
                .animation(done ? .easeOut(duration: SketchTick.drawDuration) : nil, value: done)
        }
        .scaleEffect(done ? 1.12 : 1)
        .frame(width: size + 8, height: size + 8)
        .animation(.spring(response: 0.28, dampingFraction: 0.5), value: done)
    }

    private var allDone: some View {
        ScrollView {
            VStack(spacing: 2) {
                Image("GazzaBouquet")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 96)
                    .accessibilityHidden(true)
                Text(store.filedToday.isEmpty ? "Nothing on today’s list." : "All done!")
                    .font(Theme.text(20, .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                if !store.filedToday.isEmpty {
                    Text("Bravissimo!")
                        .font(Theme.hand(22))
                        .foregroundStyle(Theme.accent)
                        // Caveat's slant runs past its last letter's box.
                        .padding(.horizontal, 6)
                        .fixedSize()
                    Text(store.filedToday.count == 1 ? "1 task finished" : "\(store.filedToday.count) tasks finished")
                        .font(Theme.text(13))
                        .foregroundStyle(Theme.faded)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Finishing

    private func toggle(_ task: TaskItem) {
        if ticked.contains(task.id) {
            pending.removeValue(forKey: task.id)?.cancel()
            ticked.remove(task.id)
            WKInterfaceDevice.current().play(.directionDown)
            return
        }
        ticked.insert(task.id)
        WKInterfaceDevice.current().play(.click)
        pending[task.id] = Task { @MainActor in
            try? await Task.sleep(for: Self.undoWindow)
            guard !Task.isCancelled else { return }
            withAnimation(.snappy(duration: 0.3)) {
                _ = store.file(task.id)
                ticked.remove(task.id)
            }
            pending[task.id] = nil
            WKInterfaceDevice.current().play(store.tasks.isEmpty ? .success : .click)
            FinitoPersistence.flush()
            await sync?.sendNow()
        }
    }
}
