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
    /// The square the button can be pressed in, where it's wider than the icon's own.
    var hitSize: CGFloat? = nil
    /// The count's height. Bigger, it sits further out, over the rim of a button's paper circle.
    var badge: CGFloat = 16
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
                            .font(Theme.text(10.5 * badge / 16, .bold))
                            .foregroundStyle(Color(red: 0.165, green: 0.114, blue: 0.09))
                            .monospacedDigit()
                            .padding(.horizontal, 4 * badge / 16)
                            .frame(minWidth: badge, minHeight: badge)
                            .background { Pigment(shape: Capsule(), color: Theme.butter) }
                            .overlay { PencilStroke(shape: Capsule(), width: 0.9) }
                            .offset(x: 9 + (badge - 16) * 1.3, y: -7 - (badge - 16) * 1.3)
                            .contentTransition(.numericText(value: Double(done)))
                    }
                }
                .scaleEffect(bounce ? 1.25 : 1)
                .frame(width: hitSize ?? 38, height: hitSize ?? 44)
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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Pigment(shape: Circle(), color: Theme.pomodoro)
                PencilStroke(shape: Circle(), opacity: 0.45, width: 1)
                SketchGlyph(kind: .plus, size: size * 0.48, color: Theme.ivory)
            }
            .frame(width: size, height: size)
            .shadow(color: Theme.ink.opacity(0.18), radius: 5, y: 3)
        }
        .buttonStyle(PopButtonStyle())
        .accessibilityLabel("Add a task")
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
    var verb = String(localized: "Finished")
    /// Said instead of the verb and title: "Postponed to tomorrow".
    var message: String? = nil
    var onUndo: () -> Void
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 47

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let message { Text(message) } else { Text("\(verb) “\(title)”") }
            }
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
