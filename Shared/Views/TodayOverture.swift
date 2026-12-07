import SwiftUI

/// A fixed-height composition means a new quip or pose never moves the task controls.
struct TodayOverture: View {
    /// The pencil line: a short stroke, mostly downward, that stops near the beak
    /// rather than touching it, the way a cartoonist flicks it in.
    private static let run = CGSize(width: 8, height: 30)

    /// Where the line stops on each portrait: a little shy of the beak, across from the
    /// middle of Gazza's column and down from the top of the portrait, measured on the art.
    static func lineEnd(for pose: GazzaPose) -> CGPoint {
        switch pose {
        // Above his raised wing, pointing down at the open beak.
        case .overwhelmed: CGPoint(x: -34, y: 50)
        case .excited, .dramatic: CGPoint(x: -22, y: 44)
        default: CGPoint(x: -44, y: 41)
        }
    }

    let reaction: GazzaReaction
    var openCount: Int
    var compact = false
    /// False where Gazza has a page of his own (the Duo opened up): then it's only the title.
    var withGazza = true
    /// What today's estimates add up to, for the note above the title.
    var plannedMinutes = 0
    @AppStorage(SettingsKey.dayHours) private var dayHours = Estimate.defaultDayHours
    @AppStorage(Feature.estimates.key) private var estimatesOn = true
    @Environment(\.dynamicTypeSize) private var textSize
    /// Theme.text follows Dynamic Type, so the stage that holds Gazza's line grows with it.
    /// Within one text size it stays fixed, so a new quip never moves the task controls.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    /// In the room above the title, so the title never moves when it appears: what the
    /// estimates add up to, or how many tasks there are once there are many.
    @ViewBuilder
    private var aboveTitle: some View {
        Group {
            if plannedMinutes > 0, estimatesOn {
                DayLoadNote(minutes: plannedMinutes, dayHours: dayHours)
            } else if openCount >= 10 {
                Text("\(openCount) tasks")
                    .font(Theme.text(13, .medium))
                    .foregroundStyle(Theme.faded)
                    .fixedSize()
            }
        }
        // Hung from a zero-height strip at the title's top edge, so it always sits just
        // above "Today", never on it.
        .frame(height: 0, alignment: .bottom)
        .offset(y: 4)
        .swapVeiled()
    }

    var body: some View {
        if textSize.isAccessibilitySize || !withGazza {
            NotebookTitle(title: String(localized: "Today"), size: SketchNavHeader.titleSize)
                .overlay(alignment: .topLeading) { aboveTitle }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 16)
                .padding(.top, compact ? 0 : SketchNavHeader.titleDrop)
                // Room under the pencil line for the Up Next card's tape.
                .padding(.bottom, withGazza ? 0 : 14)
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    // On the iPhone, every page's title alike; the Mac keeps its big brushed one.
                    Group {
                        if compact {
                            NotebookTitle(title: String(localized: "Today"), size: 36, weight: .bold, brush: true)
                        } else {
                            NotebookTitle(title: String(localized: "Today"), size: SketchNavHeader.titleSize)
                        }
                    }
                        // In the room above the title, so the title never moves when it appears.
                        .overlay(alignment: .topLeading) { aboveTitle }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, compact ? 34 : 16 + SketchNavHeader.titleDrop - 14)
                VStack(spacing: 0) {
                    let column: CGFloat = compact ? 168 : 180
                    let width: CGFloat = compact ? 136 : 160
                    let end = Self.lineEnd(for: reaction.pose)
                    let startX = end.x - Self.run.width
                    // The words sit centred just over where the line starts, but stay clear
                    // of "Today" and inside the screen.
                    // "Today" widens with Dynamic Type, so the words step right with it.
                    let clearOfTitle = -60 + 90 * (textScale - 1)
                    let centre = min(max(startX + 8, clearOfTitle), column / 2 - width / 2)
                    GazzaSpeech(text: reaction.line, size: compact ? 22 : 26,
                                pointer: SpeechPointer(at: 0.5 + (startX - centre) / width,
                                                       to: Self.run, bow: 7))
                        .frame(width: width)
                        .offset(x: centre)
                        .frame(maxWidth: .infinity, minHeight: (compact ? 55 : 45) * textScale,
                               maxHeight: (compact ? 92 : 86) * textScale, alignment: .bottom)
                        // The line ends just above the beak, inside the portrait's frame.
                        .padding(.bottom, -end.y)
                        .zIndex(1)
                    GazzaTaskPortrait(pose: reaction.pose)
                        .frame(height: GazzaTaskPortrait.portraitHeight)
                }
                .frame(width: compact ? 168 : 180)
                .swapVeiled()
            }
            .frame(height: (compact ? 217 : 211) + (compact ? 92 : 86) * (textScale - 1))
            .padding(.top, 14)
        }
    }
}
