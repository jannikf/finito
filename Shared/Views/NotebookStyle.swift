import SwiftUI

/// The few red marks that make Finito a notebook: an underline and a piece of tape.
/// Decorations never take input or participate in accessibility.
struct NotebookUnderline: View {
    var width: CGFloat = 110

    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: 2, y: 7))
            path.addQuadCurve(to: CGPoint(x: size.width - 2, y: 5),
                              control: CGPoint(x: size.width * 0.48, y: -2))
            context.stroke(path, with: .color(Theme.accent),
                           style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
        }
        .frame(width: width, height: 10)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct NotebookTape: View {
    var body: some View {
        Pigment(shape: SketchShape(radius: 1, wobble: 1.2), color: Theme.pomodoro.opacity(0.82))
            .frame(width: 48, height: 17)
            .rotationEffect(.degrees(-7))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct NotebookCard: ViewModifier {
    var tilted: Bool

    func body(content: Content) -> some View {
        // Only the paper tilts. Text, hit targets, and measured drag slots stay level.
        content.background {
            SketchShape(radius: 13)
                .fill(Theme.slip)
                .overlay { PencilStroke(shape: SketchShape(radius: 13), opacity: 0.72, width: 0.9) }
                .rotationEffect(.degrees(tilted ? 1 : 0))
                .shadow(color: Theme.ink.opacity(0.09), radius: 5, y: 3)
        }
        .overlay(alignment: .topLeading) {
            NotebookTape().offset(x: 27, y: -8)
        }
    }
}

extension View {
    func notebookCard(tilted: Bool = true) -> some View {
        modifier(NotebookCard(tilted: tilted))
    }
}

struct NotebookTitle: View {
    let title: String
    var size: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.text(size, .heavy))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            NotebookUnderline(width: min(130, CGFloat(title.count) * 17))
        }
    }
}

/// Speech is live text, so it remains readable in dark mode and at larger text sizes.
struct GazzaSpeech: View {
    let text: String
    var size: CGFloat = 20

    var body: some View {
        Text(text)
            .font(Theme.hand(size))
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(text)
            .accessibilityIdentifier("gazzaDialogue")
    }
}

struct GazzaPortrait: View {
    let pose: GazzaPose

    var body: some View {
        Image(decorative: pose.rawValue)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

/// A portrait crop for the small stage above Up Next; the full pose is used elsewhere.
struct GazzaBust: View {
    let pose: GazzaPose

    var body: some View {
        GeometryReader { geometry in
            Image(decorative: pose.rawValue)
                .resizable()
                .scaledToFit()
                .frame(width: geometry.size.width * 1.25, height: geometry.size.width * 1.25)
                .offset(x: -geometry.size.width * 0.125, y: -geometry.size.width * 0.1)
        }
        .clipped()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// A fixed-height composition means a new quip or pose never moves the task controls.
struct TodayOverture: View {
    let reaction: GazzaReaction
    var openCount: Int
    var compact = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if textSize.isAccessibilitySize {
            NotebookTitle(title: "Today", size: 32)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 9) {
                    if openCount >= 10 {
                        Text("\(openCount) tasks")
                            .font(Theme.text(13, .medium))
                            .foregroundStyle(Theme.faded)
                    }
                    NotebookTitle(title: "Today", size: compact ? 30 : 36)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, compact ? 34 : 43)
                VStack(spacing: 0) {
                    GazzaSpeech(text: reaction.line, size: compact ? 18 : 20)
                        .frame(maxWidth: .infinity, minHeight: 55, maxHeight: 76)
                    GazzaBust(pose: reaction.pose)
                        .frame(height: compact ? 125 : 137)
                }
                .frame(width: compact ? 168 : 180)
            }
            .frame(height: compact ? 205 : 233)
            .padding(.top, 14)
        }
    }
}

struct WorkbenchState: View {
    let cleared: Bool
    let completedCount: Int
    let reaction: GazzaReaction
    var compact = false
    let openCompleted: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                NotebookTitle(title: "Today", size: compact ? 30 : 36)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 24)
                GazzaSpeech(text: reaction.line, size: compact ? 22 : 25)
                    .padding(.top, 24)
                GazzaPortrait(pose: reaction.pose)
                    .frame(height: compact ? 200 : 245)
                    .padding(.top, 8)
                Text(cleared ? "All done!" : "A clear workbench.")
                    .font(Theme.text(compact ? 28 : 31, .heavy))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 22)
                    .accessibilityIdentifier("workbenchStatus")
                if cleared { NotebookUnderline(width: 140).padding(.top, 4) }
                Text(cleared ? "\(completedCount) tasks completed today" : "Tap + to add your first task.")
                    .font(Theme.text(compact ? 16 : 18))
                    .foregroundStyle(Theme.faded)
                    .multilineTextAlignment(.center)
                    .padding(.top, 16)
                if cleared {
                    Button("View completed", action: openCompleted)
                        .buttonStyle(.plain)
                        .font(Theme.text(16, .medium))
                        .foregroundStyle(Theme.accent)
                        .padding(.top, 18)
                }
            }
            .padding(.horizontal, compact ? 28 : 23)
            .padding(.bottom, 100)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}
