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

    /// Overwhelmed, his raised wing covers his head and beak, and above him there's no room
    /// for his words clear of it, of a Christmas hat and of the header: they stand to his
    /// left instead, under "Today", with the line across to his wing.
    static func speaksBeside(_ pose: GazzaPose) -> Bool { pose == .overwhelmed }

    let reaction: GazzaReaction
    var openCount: Int
    var compact = false
    /// False where Gazza has a page of his own (the Duo opened up): then it's only the title.
    var withGazza = true
    @Environment(\.dynamicTypeSize) private var textSize
    /// Theme.text follows Dynamic Type, so the stage that holds Gazza's line grows with it.
    /// Within one text size it stays fixed, so a new quip never moves the task controls.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    /// In the room above the title, so the title never moves when it appears: how many
    /// tasks there are once there are many.
    @ViewBuilder
    private var aboveTitle: some View {
        Group {
            if openCount >= 10 {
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

    /// On iPhone Gazza stands a little higher on the card; the Mac keeps him where the art
    /// puts him.
    private var lift: CGFloat { compact ? 0 : GazzaTaskPortrait.cardLift }

    /// The words beside him (see `speaksBeside`), measured from the stage's top and from
    /// the left edge of Gazza's column. His wing's tip is 42 pt into the picture, which
    /// overhangs the column by 21 (27 on the Mac), and 40 pt below its top.
    private var besideWords: some View {
        let words: CGFloat = 140
        let fromColumn: CGFloat = 26
        let top: CGFloat = (compact ? 96 : 76) + (compact ? 92 : 86) * (textScale - 1)
        let portraitTop: CGFloat = (compact ? 217 : 191) + (compact ? 92 : 86) * (textScale - 1)
            - GazzaTaskPortrait.portraitHeight - lift
        let wingTip = CGPoint(x: (compact ? -27 : -21) + 42, y: portraitTop + 40)
        let size: CGFloat = 22
        let gap = size * 6 / 26
        // The line leaves the words' end, 0.4 of the way down two lines, and stops short of
        // the wing.
        let start = CGPoint(x: -fromColumn + gap, y: top + 2 * size * 28 / 26 * textScale * 0.4)
        return GazzaSpeech(text: reaction.line, size: size,
                           pointer: SpeechPointer(at: 1, to: CGSize(width: wingTip.x - 6 - start.x,
                                                                   height: wingTip.y - start.y),
                                                  bow: -3, beside: 0.4),
                           flushRight: true)
            .frame(width: words)
            .padding(.top, top)
            .padding(.trailing, (compact ? 168 : 180) + fromColumn)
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
                        .opacity(Self.speaksBeside(reaction.pose) ? 0 : 1)
                        .frame(maxWidth: .infinity, minHeight: (compact ? 55 : 45) * textScale,
                               maxHeight: (compact ? 92 : 86) * textScale, alignment: .bottom)
                        // The line ends just above the beak, inside the portrait's frame.
                        .padding(.bottom, -end.y)
                        .zIndex(1)
                    GazzaTaskPortrait(pose: reaction.pose, lift: lift)
                        .frame(height: GazzaTaskPortrait.portraitHeight)
                }
                .offset(y: -lift)
                .frame(width: compact ? 168 : 180)
                .swapVeiled()
            }
            .frame(height: (compact ? 217 : 191) + (compact ? 92 : 86) * (textScale - 1))
            .overlay(alignment: .topTrailing) {
                if Self.speaksBeside(reaction.pose) { besideWords }
            }
            .padding(.top, 14)
        }
    }
}
