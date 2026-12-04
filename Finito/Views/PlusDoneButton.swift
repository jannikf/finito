import SwiftUI

/// The big + in the corner. While a task is being typed or renamed it turns into Done: the red
/// circle stretches into a paper slip and the + gives way to the word, and back again after.
/// While a task is carried it becomes an eraser: drop the task on it to remove it.
struct PlusDoneButton: View {
    /// Showing Done rather than +.
    let isDone: Bool
    /// A task is being carried: an eraser rather than +.
    var erasing = false
    /// The carried task is over it, and letting go removes it.
    var eraserHot = false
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
                    .rotationEffect(.degrees(isDone ? 90 : erasing ? 45 : 0))
                    .scaleEffect(isDone || erasing ? 0.4 : 1)
                    .opacity(isDone || erasing ? 0 : 1)
                SketchGlyph(kind: .eraser, size: plusSize * 0.5, color: Theme.ivory)
                    .rotationEffect(.degrees(eraserHot ? -12 : 0))
                    .scaleEffect(erasing ? 1 : 0.4)
                    .opacity(erasing && !isDone ? 1 : 0)
                Text("Done")
                    .font(Theme.text(17, .bold))
                    .foregroundStyle(Theme.accent)
                    .fixedSize()
                    .scaleEffect(isDone ? 1 : 0.6)
                    .opacity(isDone ? 1 : 0)
            }
            .frame(width: isDone ? doneSize.width : plusSize, height: isDone ? doneSize.height : plusSize)
            .scaleEffect(eraserHot ? 1.22 : 1)
            .shadow(color: Theme.ink.opacity(isDone ? 0.12 : eraserHot ? 0.28 : 0.18), radius: eraserHot ? 8 : 5, y: 3)
            .contentShape(Rectangle())
        }
        .buttonStyle(PopButtonStyle())
        .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.78), value: isDone)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: erasing)
        .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.6), value: eraserHot)
        .accessibilityLabel(isDone ? "Done" : erasing ? "Drop here to remove" : "Add a task")
        .accessibilityIdentifier(isDone ? "doneTypingButton" : "addTaskButton")
    }
}
