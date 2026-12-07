import SwiftUI

/// On a task row: this one is suggested for Up Next, and why ("Fits before 10:00"). A tap
/// moves it there. Drawn over the row's end, so the row keeps its size.
struct UpNextHintChip: View {
    let reason: UpNextAdvisor.Reason
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                SketchGlyph(kind: .right, size: 10, color: Theme.accent)
                    .rotationEffect(.degrees(-90))
                Text(UpNextAdvisor.label(reason))
                    .font(Theme.text(13, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 9)
            .frame(height: 26)
            .sketchCard(radius: 13, strength: 0.5)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(UpNextAdvisor.spoken(reason))
        .accessibilityHint("Moves it to Up Next")
        .accessibilityIdentifier("upNextHint")
    }
}

/// Whether to suggest, and the suggestion for the list as it stands. The calendar is
/// looked at again as the minutes pass.
@MainActor
enum UpNextHints {
    static func suggestion(on: Bool, tasks: [TaskItem], now: Date, calendar: Calendar) -> UpNextAdvisor.Suggestion? {
        guard on else { return nil }
        return UpNextAdvisor.suggest(tasks: tasks, now: now, nextEvent: UpNextCalendar.shared.nextEvent,
                                     calendar: calendar)
    }
}

extension View {
    /// Moves the suggestions' clock on each minute, and when the app comes back, and looks
    /// at the calendar again then.
    func upNextHintClock(_ clock: Binding<Date>, on: Bool) -> some View {
        modifier(UpNextHintClock(clock: clock, on: on))
    }
}

private struct UpNextHintClock: ViewModifier {
    @Binding var clock: Date
    let on: Bool
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task(id: on) {
                guard on else { return }
                while !Task.isCancelled {
                    tick()
                    try? await Task.sleep(for: .seconds(60))
                }
            }
            .onChange(of: scenePhase) { _, phase in if phase == .active, on { tick() } }
    }

    private func tick() {
        UpNextCalendar.shared.refresh()
        clock = Date()
    }
}
