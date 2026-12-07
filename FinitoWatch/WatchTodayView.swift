import SwiftUI
import WatchKit

/// Finito's colours, as on the iPhone in the dark: the watch is always dark.
enum WatchTheme {
    static let ink = Color(red: 1, green: 0.945, blue: 0.867)
    static let faded = Color(red: 0.812, green: 0.71, blue: 0.647)
    static let slip = Color(red: 0.239, green: 0.169, blue: 0.149)
    static let accent = Color(red: 1, green: 0.541, blue: 0.463)
    static let butter = Color(red: 0.965, green: 0.788, blue: 0.271)
}

/// Today: Up Next as a card, the rest under it. A tap on a circle ticks the task; it's filed a
/// moment later, so a second tap in that moment takes it back.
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
            .navigationTitle("Finito")
        }
        .tint(WatchTheme.accent)
    }

    private func list(first: TaskItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Up Next")
                    .font(.system(.footnote, design: .rounded).weight(.semibold).italic())
                    .foregroundStyle(WatchTheme.accent)
                    .padding(.leading, 4)
                upNextCard(first)
                let rest = Array(store.tasks.dropFirst())
                if !rest.isEmpty {
                    Text(rest.count == 1 ? "1 more after it" : "\(rest.count) more after it")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(WatchTheme.faded)
                        .padding(.leading, 4)
                        .padding(.top, 4)
                    ForEach(rest) { task in
                        row(task)
                    }
                }
            }
        }
    }

    private func upNextCard(_ task: TaskItem) -> some View {
        Button { toggle(task) } label: {
            HStack(alignment: .center, spacing: 10) {
                check(ticked.contains(task.id), size: 30)
                Text(task.title)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(WatchTheme.ink)
                    .strikethrough(ticked.contains(task.id), color: WatchTheme.ink.opacity(0.6))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(WatchTheme.slip, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ticked.contains(task.id) ? String(localized: "\(task.title), done") : task.title)
        .accessibilityHint(ticked.contains(task.id) ? "Tap to undo" : "Tap to finish")
    }

    private func row(_ task: TaskItem) -> some View {
        Button { toggle(task) } label: {
            HStack(spacing: 10) {
                check(ticked.contains(task.id), size: 22)
                Text(task.title)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(WatchTheme.ink)
                    .strikethrough(ticked.contains(task.id), color: WatchTheme.ink.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ticked.contains(task.id) ? String(localized: "\(task.title), done") : task.title)
        .accessibilityHint(ticked.contains(task.id) ? "Tap to undo" : "Tap to finish")
    }

    private func check(_ done: Bool, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(done ? WatchTheme.butter : .clear)
            Circle()
                .strokeBorder(done ? WatchTheme.butter : WatchTheme.ink.opacity(0.8), lineWidth: 2)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.8))
            }
        }
        .frame(width: size, height: size)
        .animation(.snappy(duration: 0.2), value: done)
    }

    private var allDone: some View {
        ScrollView {
            VStack(spacing: 6) {
                Image("GazzaBouquet")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 90)
                    .accessibilityHidden(true)
                Text(store.filedToday.isEmpty ? "Nothing on today’s list." : "All done today. Bravissimo!")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(WatchTheme.ink)
                    .multilineTextAlignment(.center)
                if !store.filedToday.isEmpty {
                    Text(store.filedToday.count == 1 ? "1 task finished" : "\(store.filedToday.count) tasks finished")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(WatchTheme.faded)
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
