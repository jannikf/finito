import SwiftUI

/// The big + in the corner. While a task is being typed or renamed it becomes Done, once the
/// keyboard is up: the red circle itself morphs into the paper slip, its corners easing and
/// its red giving way to paper, while the + turns away and the word comes in. Back again after.
struct PlusDoneButton: View {
    /// A task is being typed or renamed.
    let isTyping: Bool
    /// Showing Done rather than +. Comes after `isTyping`, once the keyboard has landed, so
    /// the + rides up with the keyboard and only then turns into Done.
    let isDone: Bool
    let onAdd: () -> Void
    let onDone: () -> Void
    /// Done as a round button the +'s size, with a check, rather than the slip with its word:
    /// for the Duo's narrow status column, which the slip would overhang.
    var roundDone = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The +'s width, and the round Done's.
    var plusSize: CGFloat = 58
    private let doneSize = CGSize(width: 104, height: 46)

    var body: some View {
        Button(action: tapped) {
            // One shape for both: a true circle as the +, a slip as Done, so it morphs, not
            // swaps. (The hand-drawn slip shape can't make a round circle.)
            let slip = isDone && !roundDone
            let shape = RoundedRectangle(cornerRadius: slip ? 12 : plusSize / 2, style: .circular)
            ZStack {
                shape.fill(Theme.slip)
                Pigment(shape: shape, color: Theme.pomodoro)
                    .opacity(isDone ? 0 : 1)
                // Drawn on the page, with no shadow: the pencil outline sets it off.
                PencilStroke(shape: shape, opacity: isDone ? 0.9 : 0.8, width: isDone ? 1 : 1.4)
                SketchGlyph(kind: .plus, size: plusSize * 0.48, color: Theme.ivory)
                    .rotationEffect(.degrees(isDone ? 90 : 0))
                    .scaleEffect(isDone ? 0.4 : 1)
                    .opacity(isDone ? 0 : 1)
                Group {
                    if roundDone {
                        SketchGlyph(kind: .check, size: plusSize * 0.42, color: Theme.doneText)
                            .rotationEffect(.degrees(isDone ? 0 : -90))
                    } else {
                        Text("Done")
                            .font(Theme.text(17, .bold))
                            .foregroundStyle(Theme.doneText)
                            .fixedSize()
                    }
                }
                .scaleEffect(isDone ? 1 : 0.6)
                .opacity(isDone ? 1 : 0)
            }
            .frame(width: slip ? doneSize.width : plusSize, height: slip ? doneSize.height : plusSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(PopButtonStyle())
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.82), value: isDone)
        .accessibilityLabel(isDone ? "Done" : "Add a task")
        .accessibilityIdentifier(isDone ? "doneTypingButton" : "addTaskButton")
    }

    /// While the keyboard is still on its way the + does nothing: a second tap there would
    /// otherwise open another row or close the one just opened.
    private func tapped() {
        if isDone { onDone() } else if !isTyping { onAdd() }
    }
}
