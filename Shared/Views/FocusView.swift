import SwiftUI

/// Focus on Up Next: Gazza conducts on his stool while the time runs down. Pause, five more
/// minutes, or finish the task; hide it, and the time keeps running on the Up Next card.
struct FocusView: View {
    let timer: FocusTimer
    /// Back to the list; the time keeps running.
    var onHide: () -> Void
    /// The task is done: complete it (the timer has already stopped).
    var onFinished: (UUID) -> Void
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let session = timer.session {
                stage(session, now: context.date)
            }
        }
    }

    private func stage(_ session: FocusTimer.Session, now: Date) -> some View {
        let left = session.left(at: now)
        let isUp = left <= 0
        return VStack(spacing: 0) {
            HStack {
                Button(action: onHide) {
                    HStack(spacing: 6) {
                        SketchGlyph(kind: .right, size: 12, color: Theme.faded).rotationEffect(.degrees(90))
                        Text("Back to the list")
                            .font(Theme.text(15, .semibold))
                            .foregroundStyle(Theme.faded)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("The time keeps running")
                .accessibilityIdentifier("focusHide")
                Spacer()
            }
            Spacer(minLength: 8)
            conductor(running: !isUp && !session.isPaused, line: line(session, left: left, isUp: isUp))
            Text(session.title)
                .font(Theme.text(compact ? 20 : 24, .semibold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.top, 14)
                .accessibilityAddTraits(.isHeader)
            Text(left.clock)
                .font(.system(size: compact ? 52 : 64, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(isUp ? Theme.accent : Theme.ink)
                .padding(.top, 6)
                .accessibilityLabel(isUp ? Text("Time’s up")
                    : Text("\(Estimate.spoken(Int((left / 60).rounded(.up)))) left"))
                .accessibilityAddTraits(.updatesFrequently)
            progress(session.progress(at: now))
                .padding(.top, 10)
                .padding(.horizontal, 40)
            Spacer(minLength: 16)
            controls(session, isUp: isUp)
        }
        .padding(.horizontal, compact ? 28 : 23)
        .padding(.top, 8)
        .padding(.bottom, 20)
        .sensoryFeedback(.success, trigger: isUp) { _, up in up }
    }

    // MARK: Gazza

    private func conductor(running: Bool, line: String) -> some View {
        VStack(spacing: 4) {
            GazzaSpeech(text: line, size: compact ? 22 : 26,
                        // Down toward his beak, which is left of centre: he faces left.
                        pointer: SpeechPointer(at: 0.42, to: CGSize(width: -10, height: 22), bow: -6))
                .frame(maxWidth: 300)
                .frame(height: compact ? 60 : 72, alignment: .bottom)
                .accessibilityLabel(Text("Gazza: \(line)"))
            // In time with a slow four: the baton sways, he bobs on the beat.
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !running || reduceMotion)) { context in
                let beat = context.date.timeIntervalSinceReferenceDate * .pi * 2 / 1.4
                let sway = running && !reduceMotion ? sin(beat) * 4 : 0
                let bob = running && !reduceMotion ? -abs(sin(beat)) * 5 : 0
                ReferenceGazza(asset: "GazzaConductor")
                    .frame(height: compact ? 170 : 230)
                    .rotationEffect(.degrees(sway), anchor: .bottom)
                    .offset(y: bob)
            }
        }
    }

    private func line(_ session: FocusTimer.Session, left: TimeInterval, isUp: Bool) -> String {
        if isUp { return String(localized: "Bravo! Time’s up. Curtain on it?") }
        if session.isPaused { return String(localized: "A fermata. Take a breath.") }
        let lines = [
            String(localized: "Andante, darling. One bar at a time."),
            String(localized: "Pianissimo. Nobody disturbs the maestro."),
            String(localized: "Eyes on the score, cara."),
            String(localized: "Tempo! Keep it steady."),
            String(localized: "The orchestra is with you."),
        ]
        // A new line every five minutes of the stretch.
        let bar = Int((session.length - left) / 300)
        return lines[bar % lines.count]
    }

    // MARK: Time and controls

    private func progress(_ fraction: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.rule.opacity(0.6))
                Capsule().fill(Theme.accent)
                    .frame(width: max(8, geo.size.width * fraction))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    private func controls(_ session: FocusTimer.Session, isUp: Bool) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                if !isUp {
                    pill(session.isPaused ? "Resume" : "Pause", id: "focusPause") {
                        session.isPaused ? timer.resume() : timer.pause()
                    }
                }
                pill("+5 min", id: "focusMore") { timer.extend() }
                    .accessibilityLabel("Five more minutes")
            }
            Button {
                let id = session.taskID
                timer.stop()
                onFinished(id)
            } label: {
                Text("Finished it")
                    .font(Theme.text(17, .bold))
                    .foregroundStyle(Theme.ivory)
                    .frame(maxWidth: 280, minHeight: 50)
                    .background(SketchShape(radius: 14).fill(Theme.pomodoro))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("focusFinished")
            Button {
                timer.stop()
                onHide()
            } label: {
                Text("Stop focusing")
                    .font(Theme.text(15, .semibold))
                    .foregroundStyle(Theme.faded)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("focusStop")
        }
    }

    private func pill(_ title: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.text(16, .semibold))
                .foregroundStyle(Theme.ink)
                .frame(minWidth: 110, minHeight: 46)
                .sketchCard(radius: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

extension View {
    /// Ends the focus once its task has left the lists (finished or deleted elsewhere).
    func endsFocusWhenGone(_ store: FinitoStore, timer: FocusTimer = .shared) -> some View {
        onChange(of: store.tasks.map(\.id), initial: true) { _, ids in
            guard let id = timer.session?.taskID, !ids.contains(id), store.laterTask(id) == nil else { return }
            timer.stop()
        }
    }
}

/// On the Up Next card, beside its label: start focusing on it, or, while focusing, the time
/// left, to open the timer again. Drawn over the label's row so it never changes the card.
struct FocusChip: View {
    let task: TaskItem
    let timer: FocusTimer
    let action: () -> Void
    @AppStorage(Feature.focusTimer.key) private var focusOn = false

    /// The visible gap between the chip and the Up Next card's top and right edges.
    static let cornerInset: CGFloat = 10
    /// Room above and below the chip that still takes the tap.
    static let tapRoom: CGFloat = 8

    var body: some View {
        // Turned off in Advanced: gone, unless its timer is running.
        if focusOn || timer.session?.taskID == task.id { chip }
    }

    private var chip: some View {
        Button(action: action) {
            Group {
                if let session = timer.session, session.taskID == task.id {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let left = session.left(at: context.date)
                        Text(left > 0 ? left.clock : String(localized: "Time’s up"))
                            .font(Theme.text(14, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(left > 0 ? Theme.ink : Theme.accent)
                    }
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: "timer")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Focus")
                            .font(Theme.text(14, .semibold))
                    }
                    .foregroundStyle(Theme.faded)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .sketchCard(radius: 14, strength: 0.5)
            .padding(.vertical, Self.tapRoom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(timer.isFocusing(on: task.id) ? "Focus timer" : "Focus on \(task.title)")
        .accessibilityHint(timer.isFocusing(on: task.id) ? "Opens the timer" : "Starts a focus timer with Gazza")
        .accessibilityIdentifier("focusChip")
    }
}
