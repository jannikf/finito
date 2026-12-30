import SwiftUI

// The pieces a task row is made of on both platforms. Each platform keeps its own row
// (Finito/Views/TaskRow.swift, FinitoMac/Views/MacTaskRow.swift) for what really differs:
// the rename field, gestures, hover and menus.

/// Where the tick-off circles sit, measured from the list's inset: the Up Next card's circle
/// and the circles below it share one centre line.
enum RowMetrics {
    static let checkCentre: CGFloat = 27
}

/// Title sizes: larger on the Up Next card.
enum TaskTitleStyle {
    static func size(isFirst: Bool) -> CGFloat { isFirst ? 23 : 18 }
    static func weight(isFirst: Bool) -> Font.Weight { isFirst ? .semibold : .medium }
    static func font(isFirst: Bool) -> Font {
        Theme.text(size(isFirst: isFirst), weight(isFirst: isFirst))
    }
}

/// About how long the Up Next task takes, pencilled in the card's bottom-right corner.
struct UpNextEstimate: View {
    let minutes: Int?
    @AppStorage(Feature.estimates.key) private var estimatesOn = true

    var body: some View {
        if let minutes, estimatesOn {
            Text(Estimate.short(minutes))
                .font(Theme.text(15, .medium))
                .foregroundStyle(Theme.faded)
                .fixedSize()
                .accessibilityHidden(true)
                .padding(.bottom, FocusChip.cornerInset + 2)
                .padding(.trailing, FocusChip.cornerInset + 4)
        }
    }
}

/// A task's title, faded and struck through in pencil once it's finished.
struct TaskTitleText: View {
    let title: String
    let isFirst: Bool
    let isStruck: Bool
    var strikeWidth: CGFloat = 1.8
    /// A small repeat mark after the title.
    var repeats = false
    /// A small bell after the title: the task comes from Apple Reminders.
    var fromReminders = false
    /// About how long it takes, pencilled after the title.
    var estimate: Int? = nil
    /// On the shared list: two small figures after the title.
    var shared = false
    @AppStorage(Feature.estimates.key) private var estimatesOn = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            text
            if repeats {
                SketchGlyph(kind: .repeats, size: isFirst ? 16 : 13, color: Theme.faded)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                    .accessibilityIdentifier("repeatMark")
            }
            if fromReminders {
                SketchGlyph(kind: .bell, size: isFirst ? 16 : 13, color: Theme.faded)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                    .accessibilityIdentifier("reminderMark")
            }
            if shared {
                Image(systemName: "person.2")
                    .font(.system(size: isFirst ? 13 : 11, weight: .semibold))
                    .foregroundStyle(Theme.faded)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
                    .accessibilityIdentifier("sharedMark")
            }
            if let estimate, estimatesOn {
                Text(Estimate.short(estimate))
                    .font(Theme.text(isFirst ? 15 : 13, .medium))
                    .foregroundStyle(Theme.faded)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
    }

    private var text: some View {
        Text(title)
            .font(TaskTitleStyle.font(isFirst: isFirst))
            .foregroundStyle(isStruck ? Theme.faded : Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .overlay {
                StrikeLine()
                    .trim(from: 0, to: isStruck ? 1 : 0)
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: strikeWidth, lineCap: .round))
            }
    }
}

/// Only on the slip being dragged: shows it's being carried.
struct LiftedGrip: View {
    var body: some View {
        SketchGlyph(kind: .grip, size: 20).frame(width: 29, height: 29)
    }
}

extension View {
    /// Keeps the row's place in `frameBook` up to date, for finished and deleted tasks to fly from.
    func reportsFrame(to frameBook: FrameBook, id: UUID) -> some View {
        background {
            GeometryReader { g in
                Color.clear
                    .onAppear { frameBook.frames[id] = g.frame(in: .global) }
                    .onChange(of: g.frame(in: .global)) { _, f in frameBook.frames[id] = f }
            }
        }
    }

    /// The faint red pencil box around a title being renamed, drawn out into the row's own spacing
    /// so starting or ending a rename doesn't move anything. With `trailing` false it stays
    /// inside the row on the right, for rows that clip.
    /// `shown` false leaves the field looking like the plain title: no box, nothing moves.
    func renameOutline(trailing: Bool = true, shown: Bool = true) -> some View {
        background {
            if shown {
                let shape = SketchShape(radius: 7, wobble: 0.4)
                shape.fill(Theme.paper)
                    .overlay { PencilStroke(shape: shape, color: Theme.accent, opacity: 0.4, width: 1) }
                    .padding(.leading, -7)
                    .padding(.trailing, trailing ? -7 : 0)
                    .padding(.vertical, -6)
            }
        }
    }
}

// MARK: - The task whose menu is open

/// A soft Limone wash with a pencil outline behind a task while its menu is open, like a line
/// marked in the notebook, so it's clear which task the menu belongs to.
struct MenuMark: View {
    /// On Up Next's card: the wash covers the card's own paper, in its shape and at its tilt,
    /// with no outline of its own, so it reads as the card being marked rather than a box in it.
    var onCard = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Limone reads much stronger on the dark paper.
        let strength = colorScheme == .dark ? 0.16 : 0.3
        Group {
            if onCard {
                Pigment(shape: SketchShape(radius: 13), color: Theme.butter)
                    .opacity(strength)
                    .rotationEffect(.degrees(1))
            } else {
                let shape = SketchShape(radius: 9, wobble: 0.5)
                Pigment(shape: shape, color: Theme.butter)
                    .opacity(strength)
                    .overlay { PencilStroke(shape: shape, opacity: 0.55, width: 0.9) }
                    .padding(.vertical, 2)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Marks the task while its menu is open: the wash comes in with the menu and fades out
    /// as it closes (at once with Reduce Motion), and VoiceOver hears the task as selected.
    /// `onCard`: Up Next, whose card paper is drawn behind this, takes the wash on the paper.
    func menuMarked(_ shown: Bool, onCard: Bool = false) -> some View {
        modifier(MenuMarked(shown: shown, onCard: onCard))
    }
}

private struct MenuMarked: ViewModifier {
    let shown: Bool
    let onCard: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background {
                if shown {
                    MenuMark(onCard: onCard)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : (shown ? .snappy(duration: 0.18) : .easeOut(duration: 0.12)), value: shown)
            .accessibilityAddTraits(shown ? .isSelected : [])
    }
}
