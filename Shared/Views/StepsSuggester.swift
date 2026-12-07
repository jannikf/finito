import SwiftUI

/// In the Plan choices: break the task into a few small ones, suggested by the on-device
/// model. The first time, it asks before reading the title. The suggestions can be picked
/// over; adding them puts them in the task's place, and the task goes to the trash.
struct StepsSuggester: View {
    let taskID: UUID
    /// The task has become its steps: the plan choices close.
    var onBrokenUp: () -> Void
    var compact = false
    @Environment(FinitoStore.self) private var store
    @AppStorage(SettingsKey.suggestSteps) private var allowed = false
    @State private var state = Phase.idle

    enum Phase: Equatable {
        case idle, thinking, failed
        case suggested([Step])
    }

    struct Step: Equatable, Identifiable {
        let id = UUID()
        var title: String
        var chosen = true
    }

    private var fontSize: CGFloat { compact ? 14 : 16 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch state {
            case .idle:
                Text(allowed ? "Turn this into a few small tasks."
                             : "Apple Intelligence can suggest a few small tasks to do instead. It reads this task’s title on this device; nothing leaves it.")
                    .font(Theme.text(fontSize - 1))
                    .foregroundStyle(Theme.faded)
                    .fixedSize(horizontal: false, vertical: true)
                Button(allowed ? "Suggest steps" : "Allow and suggest steps") {
                    allowed = true
                    suggest()
                }
                .buttonStyle(SketchButtonStyle(primary: false, height: compact ? 34 : 44, fontSize: fontSize))
                .accessibilityIdentifier("suggestSteps")
            case .thinking:
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Thinking of steps…")
                        .font(Theme.text(fontSize - 1))
                        .foregroundStyle(Theme.faded)
                }
                .frame(minHeight: compact ? 34 : 44)
            case .failed:
                Text("No steps came to mind for this one.")
                    .font(Theme.text(fontSize - 1))
                    .foregroundStyle(Theme.faded)
                Button("Try again", action: suggest)
                    .buttonStyle(SketchButtonStyle(primary: false, height: compact ? 34 : 44, fontSize: fontSize))
            case .suggested(let steps):
                suggestions(steps)
            }
        }
        .animation(.snappy(duration: 0.2), value: state)
    }

    private func suggestions(_ steps: [Step]) -> some View {
        let chosen = steps.filter(\.chosen)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(steps) { step in
                Button {
                    toggle(step.id)
                } label: {
                    HStack(spacing: 10) {
                        SketchCheck(size: compact ? 16 : 20, done: step.chosen)
                        Text(step.title)
                            .font(Theme.text(fontSize, .medium))
                            .foregroundStyle(step.chosen ? Theme.ink : Theme.faded)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: compact ? 28 : 40)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(step.chosen ? .isSelected : [])
                .accessibilityHint("Chooses whether to add this step")
            }
            HStack(spacing: 10) {
                Button("Try again", action: suggest)
                    .buttonStyle(SketchButtonStyle(primary: false, height: compact ? 34 : 44, fontSize: fontSize))
                Button(chosen.count == 1 ? "Add 1 step" : "Add \(chosen.count) steps") {
                    add(chosen.map(\.title))
                }
                .buttonStyle(SketchButtonStyle(height: compact ? 34 : 44, fontSize: fontSize))
                .disabled(chosen.isEmpty)
                .accessibilityHint("Puts the steps in this task’s place")
                .accessibilityIdentifier("addSteps")
            }
            .padding(.top, 8)
        }
    }

    private func toggle(_ id: UUID) {
        guard case .suggested(var steps) = state, let i = steps.firstIndex(where: { $0.id == id }) else { return }
        steps[i].chosen.toggle()
        state = .suggested(steps)
    }

    private func suggest() {
        guard let title = store.task(taskID)?.title else { return }
        state = .thinking
        Task {
            if let steps = await StepsModel.suggest(for: title) {
                state = .suggested(steps.map { Step(title: $0) })
                Announce.say(String(localized: "\(steps.count) steps suggested"))
            } else {
                state = .failed
            }
        }
    }

    private func add(_ titles: [String]) {
        guard let title = store.task(taskID)?.title else { return }
        withAnimation(.snappy) { store.breakUp(taskID, into: titles) }
        Announce.say(titles.count == 1 ? String(localized: "\(title) is now 1 step")
                                        : String(localized: "\(title) is now \(titles.count) steps"))
        onBrokenUp()
    }
}
