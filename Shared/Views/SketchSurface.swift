import SwiftUI

struct SketchPaper: View {
    var shade: Color = Theme.paper
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // As in the sketches: Mozzarella with the paper scan multiplied over it.
        shade.overlay {
            Image(decorative: "FinitoPaper")
                .resizable(resizingMode: .tile)
                .opacity(colorScheme == .dark ? 0.12 : 0.39)
                .blendMode(colorScheme == .dark ? .softLight : .multiply)
        }
        .accessibilityHidden(true)
    }
}

struct CompletedButton: View {
    let done: Int
    var landings = 0
    var size: CGFloat = 21
    /// Where the icon is on screen, for tiles flying in. Not state: writing it mustn't
    /// redraw the screen, which would move the icon and report again, round and round.
    let frame: FrameBox
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bounce = false

    var body: some View {
        Button(action: action) {
            SketchGlyph(kind: .sunset, size: size + 3)
                .background {
                    GeometryReader { g in
                        Color.clear
                            .onAppear { frame.frame = g.frame(in: .global) }
                            .onChange(of: g.frame(in: .global)) { _, f in frame.frame = f }
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if done > 0 {
                        Text("\(done)")
                            .font(Theme.text(10.5, .bold))
                            .foregroundStyle(Color(red: 0.165, green: 0.114, blue: 0.09))
                            .monospacedDigit()
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background { Pigment(shape: Capsule(), color: Theme.butter) }
                            .overlay { PencilStroke(shape: Capsule(), width: 0.9) }
                            .offset(x: 9, y: -7)
                            .contentTransition(.numericText(value: Double(done)))
                    }
                }
                .scaleEffect(bounce ? 1.25 : 1)
                .frame(width: 38, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onChange(of: landings) { _, _ in
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { bounce = true } completion: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.45)) { bounce = false }
            }
        }
        .accessibilityLabel("Completed tasks, \(done) completed today")
        .accessibilityIdentifier("completedTasksButton")
    }

    /// Where a flying tile ends: a small tile at the centre of the icon.
    static func target(in frame: CGRect) -> CGRect {
        CGRect(x: frame.midX - 6, y: frame.midY - 6, width: 12, height: 12)
    }
}

/// The big red + that floats over the bottom corner of the list.
struct FloatingPlusButton: View {
    var size: CGFloat = 58
    /// A task is being dragged: an eraser rather than +, to drop it on and remove it.
    var erasing = false
    /// The dragged task is over it, and letting go removes it.
    var eraserHot = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                Pigment(shape: Circle(), color: Theme.pomodoro)
                PencilStroke(shape: Circle(), opacity: 0.45, width: 1)
                SketchGlyph(kind: .plus, size: size * 0.48, color: Theme.ivory)
                    .rotationEffect(.degrees(erasing ? 45 : 0))
                    .scaleEffect(erasing ? 0.4 : 1)
                    .opacity(erasing ? 0 : 1)
                SketchGlyph(kind: .eraser, size: size * 0.5, color: Theme.ivory)
                    .rotationEffect(.degrees(eraserHot ? -12 : 0))
                    .scaleEffect(erasing ? 1 : 0.4)
                    .opacity(erasing ? 1 : 0)
            }
            .frame(width: size, height: size)
            .scaleEffect(eraserHot ? 1.22 : 1)
            .shadow(color: Theme.ink.opacity(eraserHot ? 0.28 : 0.18), radius: eraserHot ? 8 : 5, y: 3)
        }
        .buttonStyle(PopButtonStyle())
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: erasing)
        .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.6), value: eraserHot)
        .accessibilityLabel(erasing ? "Drop here to remove" : "Add a task")
        .accessibilityIdentifier("addTaskButton")
    }
}

/// Squeezes on press and springs back.
struct PopButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

/// "Finished “…”  Undo", the brown slip that follows a finished task.
struct UndoToast: View {
    let title: String
    var verb = "Finished"
    var onUndo: () -> Void
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 47

    var body: some View {
        HStack(spacing: 12) {
            Text("\(verb) “\(title)”")
                .font(Theme.text(14, .medium))
                .foregroundStyle(Theme.ivory)
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Undo", action: onUndo)
                .buttonStyle(.plain)
                .font(Theme.text(14, .bold))
                .foregroundStyle(Theme.butter)
                .accessibilityIdentifier("undoButton")
        }
        .padding(.horizontal, 13)
        .frame(height: height)
        .background { SketchShape(radius: 11).fill(Theme.toast) }
    }
}
