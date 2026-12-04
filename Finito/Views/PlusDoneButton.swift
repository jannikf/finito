import SwiftUI

/// The big + in the corner. While a task is being typed or renamed it turns into Done: the red
/// circle stretches into a paper slip and the + gives way to the word, and back again after.
struct PlusDoneButton: View {
    /// Showing Done rather than +.
    let isDone: Bool
    let onAdd: () -> Void
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let plusSize: CGFloat = 58
    private let doneSize = CGSize(width: 104, height: 46)

    var body: some View {
        Button(action: isDone ? onDone : onAdd) {
            // The red + stretches as a capsule while the hand-drawn paper slip takes over, so
            // Done keeps the sketch's slightly uneven edges.
            let slip = SketchShape(radius: 12, wobble: 0.5)
            ZStack {
                ZStack {
                    Pigment(shape: Capsule(), color: Theme.pomodoro)
                    PencilStroke(shape: Capsule(), opacity: 0.45, width: 1)
                }
                .opacity(isDone ? 0 : 1)
                ZStack {
                    slip.fill(Theme.slip)
                    PencilStroke(shape: slip)
                }
                .opacity(isDone ? 1 : 0)
                SketchGlyph(kind: .plus, size: plusSize * 0.48, color: Theme.ivory)
                    .rotationEffect(.degrees(isDone ? 90 : 0))
                    .scaleEffect(isDone ? 0.4 : 1)
                    .opacity(isDone ? 0 : 1)
                Text("Done")
                    .font(Theme.text(17, .bold))
                    .foregroundStyle(Theme.doneText)
                    .fixedSize()
                    .scaleEffect(isDone ? 1 : 0.6)
                    .opacity(isDone ? 1 : 0)
            }
            .frame(width: isDone ? doneSize.width : plusSize, height: isDone ? doneSize.height : plusSize)
            .shadow(color: Theme.ink.opacity(isDone ? 0.12 : 0.18), radius: 5, y: 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(PopButtonStyle())
        .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.78), value: isDone)
        .accessibilityLabel(isDone ? "Done" : "Add a task")
        .accessibilityIdentifier(isDone ? "doneTypingButton" : "addTaskButton")
    }
}
