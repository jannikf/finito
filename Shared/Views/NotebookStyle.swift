import SwiftUI

/// The few red marks that make Finito a notebook: an underline and a piece of tape.
/// Decorations never take input or participate in accessibility.
struct NotebookUnderline: View {
    var width: CGFloat = 110

    var body: some View {
        TodayBrushUnderline(width: width)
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

/// A tapered, dry-brush gesture rather than a uniform stroked curve.
struct TodayBrushUnderline: View {
    var width: CGFloat = 120

    var body: some View {
        Canvas { context, size in
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: x * size.width, y: y * size.height)
            }
            var mark = Path()
            mark.move(to: point(0.01, 0.63))
            mark.addCurve(to: point(0.99, 0.77), control1: point(0.30, 0.02), control2: point(0.67, 0.10))
            mark.addCurve(to: point(0.02, 0.99), control1: point(0.67, 0.60), control2: point(0.30, 0.50))
            mark.closeSubpath()
            context.fill(mark, with: .color(Theme.pomodoro))
            // Sparse paper-coloured bristle gaps follow the sweep, without a repeating texture.
            for (start, end, y) in [(0.08, 0.25, 0.66), (0.32, 0.52, 0.42), (0.63, 0.81, 0.49)] {
                var grain = Path()
                grain.move(to: point(start, y))
                grain.addQuadCurve(to: point(end, y - 0.04), control: point((start + end) / 2, y - 0.07))
                context.stroke(grain, with: .color(Theme.paper.opacity(0.20)), lineWidth: 0.25)
            }
        }
        .frame(width: width, height: 11)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct NotebookCard: ViewModifier {
    var tilted: Bool
    var shown: Bool

    func body(content: Content) -> some View {
        // Only the paper tilts. Text, hit targets, and measured drag slots stay level.
        // Hidden, it leaves the content as it is, so a view can go on and off the card
        // without being rebuilt.
        content.background {
            if shown {
                SketchShape(radius: 13)
                    .fill(Theme.slip)
                    .overlay { PencilStroke(shape: SketchShape(radius: 13), opacity: 0.72, width: 0.9) }
                    .rotationEffect(.degrees(tilted ? 1 : 0))
                    .shadow(color: Theme.ink.opacity(0.09), radius: 5, y: 3)
            }
        }
        .overlay(alignment: .topLeading) {
            if shown { NotebookTape().offset(x: 27, y: -8) }
        }
    }
}

extension View {
    func notebookCard(tilted: Bool = true, shown: Bool = true) -> some View {
        modifier(NotebookCard(tilted: tilted, shown: shown))
    }
}

// MARK: Swapping the empty state and the list

/// How far the content around "Today" is shown while the empty state and the list swap:
/// 1 at rest. The title itself is drawn in the same place by both, so it never fades.
private struct SwapVeilKey: EnvironmentKey {
    static let defaultValue: Double = 1
}

extension EnvironmentValues {
    var swapVeil: Double {
        get { self[SwapVeilKey.self] }
        set { self[SwapVeilKey.self] = newValue }
    }
}

/// Hands the swap's progress to the views inside as `swapVeil`, so each fades only what
/// surrounds the title. Animatable, so the value steps through every frame: an environment
/// value set straight from a transition phase would jump.
private struct SwapVeil: ViewModifier, Animatable {
    var veil: Double

    nonisolated var animatableData: Double {
        get { veil }
        set { veil = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.swapVeil, veil)
    }
}

/// The outgoing content goes first and the incoming content follows once it has gone,
/// so the two never show over each other, while "Today" holds still throughout.
@MainActor
enum TodaySwap {
    static let out: Double = 0.14
    private static let veil = AnyTransition.modifier(active: SwapVeil(veil: 0), identity: SwapVeil(veil: 1))
    /// The outgoing view fades as a whole: a view being removed no longer updates inside,
    /// so it can't fade by parts. Its "Today" sits on the incoming one's, which is solid
    /// from the start, so the title still doesn't flicker.
    static let swap = AnyTransition.asymmetric(
        insertion: veil.animation(.easeOut(duration: 0.24).delay(out)),
        removal: .opacity.animation(.easeIn(duration: out)))
}

private struct SwapVeiled: ViewModifier {
    @Environment(\.swapVeil) private var veil

    func body(content: Content) -> some View {
        content.opacity(veil)
    }
}

extension View {
    /// Fades with the swap between the empty state and the list.
    func swapVeiled() -> some View { modifier(SwapVeiled()) }
}

struct NotebookTitle: View {
    let title: String
    var size: CGFloat = 34
    var weight: Font.Weight = .bold
    var brush = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.text(size, weight))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if brush {
                TodayBrushUnderline(width: size * 2.85)
            } else {
                NotebookUnderline(width: min(130, CGFloat(title.count) * 17))
            }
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

/// Reference-derived illustrations keep the approved pose and silhouette intact.
struct ReferenceGazza: View {
    let asset: String

    var body: some View {
        Image(decorative: asset)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

private struct TodayGazzaPortrait: View {
    let pose: GazzaPose

    var body: some View {
        if pose == .overwhelmed {
            ReferenceGazza(asset: "GazzaTodayOverwhelmed")
                .frame(width: 230, height: 140)
                .offset(x: -25, y: 35)
        } else if pose == .confident || pose == .proud || pose == .sceptical || pose == .excited || pose == .dramatic {
            GeometryReader { geometry in
                ReferenceGazza(asset: pose == .confident || pose == .proud || pose == .sceptical ? "GazzaTodayConfident" : "GazzaEncore")
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
                    .offset(y: 6)
            }
            .clipped()
        } else {
            GazzaBust(pose: pose)
        }
    }
}

/// A fixed-height composition means a new quip or pose never moves the task controls.
struct TodayOverture: View {
    let reaction: GazzaReaction
    var openCount: Int
    var compact = false
    @Environment(\.dynamicTypeSize) private var textSize
    /// Theme.text follows Dynamic Type, so the stage that holds Gazza's line grows with it.
    /// Within one text size it stays fixed, so a new quip never moves the task controls.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    var body: some View {
        if textSize.isAccessibilitySize {
            NotebookTitle(title: "Today", size: 32)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    NotebookTitle(title: "Today", size: compact ? 36 : 42, weight: .bold, brush: true)
                        // In the room above the title, so the title never moves when it appears.
                        .overlay(alignment: .topLeading) {
                            if openCount >= 10 {
                                Text("\(openCount) tasks")
                                    .font(Theme.text(13, .medium))
                                    .foregroundStyle(Theme.faded)
                                    .fixedSize()
                                    .alignmentGuide(.top) { $0[.bottom] + 9 }
                                    .swapVeiled()
                            }
                        }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, compact ? 34 : 43)
                VStack(spacing: 0) {
                    GazzaSpeech(text: reaction.line, size: compact ? 18 : 20)
                        .frame(maxWidth: .infinity, minHeight: (compact ? 55 : 45) * textScale,
                               maxHeight: (compact ? 76 : 65) * textScale)
                    TodayGazzaPortrait(pose: reaction.pose)
                        .frame(height: 125)
                }
                .frame(width: compact ? 168 : 180)
                .swapVeiled()
            }
            .frame(height: (compact ? 205 : 183) + (compact ? 76 : 65) * (textScale - 1))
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

    private var completedSummary: String {
        completedCount == 1 ? "1 task completed today" : "\(completedCount) tasks completed today"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 8) {
                    NotebookTitle(title: "Today", size: compact ? 36 : 42, weight: .bold, brush: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Exactly where TodayOverture puts it (14 + 43, or 14 + 34 compact), so
                        // "Today" stays put when the first task arrives or the last one goes.
                        .padding(.top, compact ? 24 : 23)
                    GazzaSpeech(text: reaction.line, size: compact ? 20 : 22)
                        .frame(width: compact ? 160 : 180)
                        .swapVeiled()
                }
                .padding(.top, compact ? 24 : 34)
                VStack(spacing: 0) {
                    ReferenceGazza(asset: cleared ? "GazzaCleared" : "GazzaEmpty")
                        .frame(height: compact ? 210 : 260)
                        .padding(.top, 14)
                    Text(cleared ? "All done!" : "A clear workbench.")
                        .font(Theme.text(cleared ? (compact ? 34 : 40) : (compact ? 25 : 28), .bold))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.top, 22)
                        .accessibilityIdentifier("workbenchStatus")
                    if cleared { NotebookUnderline(width: 145).padding(.top, 4) }
                    Text(cleared ? completedSummary : "Tap + to add your first task.")
                        .font(Theme.text(compact ? 16 : 18))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)
                    if cleared {
                        Button("View completed", action: openCompleted)
                            .buttonStyle(.plain)
                            .font(Theme.text(18, .medium))
                            .foregroundStyle(Theme.accent)
                            .underline()
                            .padding(.top, 18)
                    }
                }
                .swapVeiled()
            }
            .padding(.horizontal, compact ? 28 : 23)
            .padding(.bottom, 100)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}
