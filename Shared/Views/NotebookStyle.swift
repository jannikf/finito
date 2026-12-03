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
    /// What the card holds. When it changes to something new, the tape is pressed on again,
    /// unrolling from the left; nil keeps it still.
    var roll: AnyHashable? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var laid: CGFloat = 1

    private let length: CGFloat = 48

    var body: some View {
        Pigment(shape: SketchShape(radius: 1, wobble: 1.2), color: Theme.pomodoro.opacity(0.82))
            .frame(width: length, height: 17)
            // Unrolled so far from the left; the roll itself rides at the end, lifted a touch.
            .mask(alignment: .leading) { Rectangle().frame(width: length * laid) }
            .offset(y: (1 - laid) * -1.5)
            .rotationEffect(.degrees(-7))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { consider(roll) }
            .onChange(of: roll) { _, key in consider(key) }
    }

    private func consider(_ key: AnyHashable?) {
        guard !reduceMotion, let elapsed = TapeRoll.rollElapsed(for: key) else { return }
        // The same card can be built more than once as it appears; each copy picks the roll
        // up where it has got to, so a later copy doesn't show the tape already on.
        let wait = TapeRoll.delay - elapsed
        if wait > 0 {
            laid = 0
            withAnimation(.timingCurve(0.3, 0.6, 0.35, 1, duration: TapeRoll.duration).delay(wait)) { laid = 1 }
        } else {
            let done = min(1, -wait / TapeRoll.duration)
            laid = done
            withAnimation(.easeOut(duration: TapeRoll.duration * (1 - done))) { laid = 1 }
        }
    }
}

/// Which card the tape was last pressed onto, shared by every card so a row coming back
/// into view, or a card redrawn, doesn't roll it again.
@MainActor
enum TapeRoll {
    /// The empty card the first task is typed onto.
    static let draft: AnyHashable = "draft"

    /// Waits for the card before to fade out, so its tape doesn't hide the new one going on.
    static let delay: TimeInterval = 0.35
    static let duration: TimeInterval = 0.8

    private static var last: AnyHashable?
    /// When the tape began going onto `last`; nil when it went on without a roll.
    private static var rollStarted: Date?

    /// The next card to appear is new, not one that was there already: its tape rolls on
    /// even if it is the first card since the app opened (the first task, typed on the Mac).
    static func rollNext() {
        last = fresh
        rollStarted = nil
    }

    private static let fresh: AnyHashable = "fresh"

    /// How far into its roll the tape on this card is, or nil if it should simply be on.
    static func rollElapsed(for key: AnyHashable?) -> TimeInterval? {
        guard let key else { return nil }
        if key == last {
            guard let rollStarted else { return nil }
            let elapsed = Date().timeIntervalSince(rollStarted)
            return elapsed < delay + duration ? elapsed : nil
        }
        let previous = last
        last = key
        // The first task typed on the draft card becomes the card's task: same tape, still
        // going on if it hadn't finished.
        if previous == draft { return rollElapsed(for: key) }
        rollStarted = nil
        // The first card since the app opened was already there, tape on, unless it is the
        // empty card + just brought out.
        if previous == nil && key != draft { return nil }
        rollStarted = Date()
        return 0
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
    var tapeRoll: AnyHashable?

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
            if shown { NotebookTape(roll: tapeRoll).offset(x: 27, y: -8) }
        }
    }
}

extension View {
    /// `tapeRoll`: what the card holds, for the tape to be pressed on again when it changes.
    func notebookCard(tilted: Bool = true, shown: Bool = true, tapeRoll: AnyHashable? = nil) -> some View {
        modifier(NotebookCard(tilted: tilted, shown: shown, tapeRoll: tapeRoll))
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

/// Where the pencil line from Gazza's words lands: it starts under the words, `at` of the way
/// across, and ends `to` away from there, at his beak. `bow` bends it sideways, as a hand
/// would, rather than ruling it straight.
struct SpeechPointer: Sendable {
    var at: CGFloat = 0.5
    var to: CGSize = CGSize(width: -8, height: 32)
    var bow: CGFloat = 9
}

/// Speech is live text, so it remains readable in dark mode and at larger text sizes.
/// Lettered in Caveat at a slight tilt, with a short pencil line toward Gazza. The type is
/// set at `size` with a line height of 28/26 of it (26 on 28 at full size), both following
/// Dynamic Type; smaller Gazzas get a smaller `size`.
struct GazzaSpeech: View {
    let text: String
    var size: CGFloat = 26
    var pointer = SpeechPointer()
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    private var lineHeight: CGFloat { size * 28 / 26 * scale }
    /// The room between the words and where the pencil line starts.
    private var gap: CGFloat { size * 6 / 26 }

    var body: some View {
        lettering
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .rotationEffect(.degrees(-3))
            .overlay(alignment: .bottomLeading) {
                GeometryReader { g in
                    let start = CGPoint(x: g.size.width * pointer.at, y: g.size.height + gap)
                    PencilFlick(from: start,
                                to: CGPoint(x: start.x + pointer.to.width, y: start.y + pointer.to.height),
                                bow: pointer.bow)
                        .fill(Theme.ink.opacity(0.9))
                }
            }
            .padding(.bottom, pointer.to.height + gap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityIdentifier("gazzaDialogue")
            .allowsHitTesting(false)
    }

    /// The stage above Gazza holds two lines of words, never more: a third would run into
    /// whatever is below. Lines break where the words breathe if the pieces fit: after a
    /// sentence first ("Ten tasks?!" / "Have mercy!"), then after a comma too ("One at a
    /// time," / "darling."), then the same a size smaller. Failing all that, the words wrap
    /// onto two lines and shrink until they fit there.
    private var lettering: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Self.phrasings(of: text), id: \.self) { phrasing in
                letters(phrasing, scale: 1).fixedSize()
            }
            ForEach(Self.phrasings(of: text), id: \.self) { phrasing in
                letters(phrasing, scale: 0.88).fixedSize()
            }
            letters(text, scale: 1)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
        }
    }

    private func letters(_ words: String, scale shrink: CGFloat) -> some View {
        let words = Self.roomy(words)
        return Group {
            if #available(iOS 26.0, macOS 26.0, *) {
                Text(words).font(Theme.hand(size * shrink)).lineHeight(.exact(points: lineHeight * shrink))
            } else {
                Text(words).font(Theme.hand(size * shrink))
            }
        }
    }

    /// Caveat's strokes run past their letters' edges (a closing "!" most of all), and the
    /// text draws only within its measured width, cutting them off; room outside the text
    /// doesn't help. A thin space at each end of every line gives the strokes room inside
    /// it, held there by a word joiner so it isn't dropped as an edge space.
    static func roomy(_ words: String) -> String {
        words.split(separator: "\n", omittingEmptySubsequences: false)
            .map { "\u{2060}\u{2009}" + $0 + "\u{2009}\u{2060}" }
            .joined(separator: "\n")
    }

    /// The text broken after its sentences, then also after its commas, without repeats.
    static func phrasings(of text: String) -> [String] {
        func broken(after marks: Set<Character>) -> String {
            var out = ""
            var previous: Character?
            for c in text {
                if c == " ", let p = previous, marks.contains(p) { out.append("\n") } else { out.append(c) }
                previous = c
            }
            return out
        }
        /// Two lines of about the same length, for words with nowhere better to break.
        func halved() -> String {
            let chars = Array(text)
            let spaces = chars.indices.filter { chars[$0] == " " }
            guard let middle = spaces.min(by: { abs($0 * 2 - chars.count) < abs($1 * 2 - chars.count) })
            else { return text }
            var out = chars
            out[middle] = "\n"
            return String(out)
        }
        var result: [String] = []
        for candidate in [broken(after: ["?", "!", ".", "…"]),
                          broken(after: ["?", "!", ".", "…", ",", ";"]), halved()]
        // Never more than two lines: the stage above Gazza has room for two.
        where candidate.split(separator: "\n").count <= 2 && !result.contains(candidate) {
            result.append(candidate)
        }
        return result
    }
}

/// A pencil stroke that swells in the middle and thins to points at both ends, along a
/// gentle curve: the speech line of a cartoon.
struct PencilFlick: Shape {
    var from: CGPoint
    var to: CGPoint
    var bow: CGFloat
    var weight: CGFloat = 2.1

    func path(in rect: CGRect) -> Path {
        let dx = to.x - from.x, dy = to.y - from.y
        let length = max(1, (dx * dx + dy * dy).squareRoot())
        // The normal to the chord: the bow pushes the middle of the stroke this way.
        let n = CGPoint(x: -dy / length, y: dx / length)
        let control = CGPoint(x: (from.x + to.x) / 2 + n.x * bow, y: (from.y + to.y) / 2 + n.y * bow)
        func point(_ t: CGFloat) -> CGPoint {
            let u = 1 - t
            return CGPoint(x: u * u * from.x + 2 * u * t * control.x + t * t * to.x,
                           y: u * u * from.y + 2 * u * t * control.y + t * t * to.y)
        }
        func tangent(_ t: CGFloat) -> CGPoint {
            let x = 2 * (1 - t) * (control.x - from.x) + 2 * t * (to.x - control.x)
            let y = 2 * (1 - t) * (control.y - from.y) + 2 * t * (to.y - control.y)
            let l = max(0.001, (x * x + y * y).squareRoot())
            return CGPoint(x: x / l, y: y / l)
        }
        let steps = 24
        var left: [CGPoint] = [], right: [CGPoint] = []
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let p = point(t), d = tangent(t)
            // Thicker near the start, where the pencil lands, and fading out at the tip.
            let half = weight / 2 * (0.3 + 0.7 * sin(.pi * (0.15 + 0.85 * t)))
            left.append(CGPoint(x: p.x - d.y * half, y: p.y + d.x * half))
            right.append(CGPoint(x: p.x + d.y * half, y: p.y - d.x * half))
        }
        // One outline: down one side and back up the other. (addLines would start a new
        // subpath each time and leave two hairline slivers instead of one stroke.)
        var path = Path()
        path.move(to: left[0])
        for p in left.dropFirst() { path.addLine(to: p) }
        for p in right.reversed() { path.addLine(to: p) }
        path.closeSubpath()
        return path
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
        // This drawing looks to the right: the line stops above the beak.
        case .satisfied: CGPoint(x: 38, y: 6)
        default: CGPoint(x: -44, y: 41)
        }
    }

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
                                    // Hung from a zero-height strip at the title's top edge,
                                    // so it always sits just above "Today", never on it.
                                    .frame(height: 0, alignment: .bottom)
                                    .offset(y: 4)
                                    .swapVeiled()
                            }
                        }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, compact ? 34 : 43)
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
                    TodayGazzaPortrait(pose: reaction.pose)
                        .frame(height: 125)
                }
                .frame(width: compact ? 168 : 180)
                .swapVeiled()
            }
            .frame(height: (compact ? 217 : 211) + (compact ? 92 : 86) * (textScale - 1))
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
                    GazzaSpeech(text: reaction.line, size: compact ? 22 : 26,
                                pointer: SpeechPointer(at: 0.35, to: CGSize(width: -14, height: 30), bow: 7))
                        .frame(width: compact ? 140 : 160)
                        // Down beside "Today", nearer Gazza, so the line can reach his beak
                        // without the words moving the title.
                        .offset(y: 44)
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
