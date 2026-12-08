import SwiftUI

/// Where the pencil line from Gazza's words lands: it starts under the words, `at` of the way
/// across, and ends `to` away from there, at his beak. `bow` bends it sideways, as a hand
/// would, rather than ruling it straight.
///
/// With `beside` set, the line starts past the words' right edge instead, `beside` of the way
/// down them, for a Gazza standing level with his words rather than under them.
struct SpeechPointer: Sendable {
    var at: CGFloat = 0.5
    var to: CGSize = CGSize(width: -8, height: 32)
    var bow: CGFloat = 9
    var beside: CGFloat? = nil
}

/// Speech is live text, so it remains readable in dark mode and at larger text sizes.
/// Lettered in Caveat at a slight tilt, with a short pencil line toward Gazza. The type is
/// set at `size` with a line height of 28/26 of it (26 on 28 at full size), both following
/// Dynamic Type; smaller Gazzas get a smaller `size`.
///
/// Gazza writes his words out rather than showing them: a pen runs along each line in turn,
/// then the pencil line toward him is drawn. The words are laid out whole from the start and
/// only revealed, so the line breaks never jump as they appear. With Reduce Motion they
/// simply appear; VoiceOver hears the whole line at once either way.
struct GazzaSpeech: View {
    let text: String
    var size: CGFloat = 26
    var pointer = SpeechPointer()
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far the pen has got, 0 to 1 across all the lines.
    @State private var written: Double = 0
    /// The pencil line toward Gazza, drawn once the words are.
    @State private var pointed: Double = 0

    /// About 28 letters a second, but never so slow that a long line keeps people waiting.
    private var writingTime: Double { min(1.6, max(0.45, Double(text.count) / 28)) }

    private var lineHeight: CGFloat { size * 28 / 26 * scale }
    /// The room between the words and where the pencil line starts.
    private var gap: CGFloat { size * 6 / 26 }

    var body: some View {
        lettering
            .mask { WritingMask(progress: written, singleLine: size * scale * 1.6, edge: size * 0.9, bleed: size * 0.5) }
            .foregroundStyle(Theme.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .rotationEffect(.degrees(-3))
            .overlay(alignment: .bottomLeading) {
                GeometryReader { g in
                    let start = pointer.beside.map { CGPoint(x: g.size.width * pointer.at + gap, y: g.size.height * $0) }
                        ?? CGPoint(x: g.size.width * pointer.at, y: g.size.height + gap)
                    PencilFlick(from: start,
                                to: CGPoint(x: start.x + pointer.to.width, y: start.y + pointer.to.height),
                                bow: pointer.bow)
                        .fill(Theme.ink.opacity(0.9))
                }
                .opacity(pointed)
            }
            // A line beside the words, toward a Gazza standing level with them, takes no room below.
            .padding(.bottom, pointer.beside == nil ? pointer.to.height + gap : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .accessibilityIdentifier("gazzaDialogue")
            .allowsHitTesting(false)
            .task(id: text) { await write() }
    }

    /// Writes the words out from the start: on first appearing and whenever they change.
    private func write() async {
        if reduceMotion {
            written = 1
            pointed = 1
            return
        }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            written = 0
            pointed = 0
        }
        // Let the blank page draw before the pen sets off.
        try? await Task.sleep(for: .milliseconds(30))
        guard !Task.isCancelled else { return }
        let time = writingTime
        withAnimation(.linear(duration: time)) { written = 1 }
        try? await Task.sleep(for: .seconds(time))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.2)) { pointed = 1 }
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
                // Low enough for the accessibility text sizes, where 0.6 still cut words off.
                .minimumScaleFactor(0.35)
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

/// The pen's progress as a mask: the words show where it has been, line after line, with a
/// soft edge where the letters are still being written. The words take one line or two (the
/// stage has room for no more), told apart by height: anything taller than `singleLine` is two.
/// The mask reaches `bleed` past the words on every side, as Caveat's loops and tails can
/// run past the lines they sit on.
private struct WritingMask: View, Animatable {
    var progress: Double
    var singleLine: CGFloat
    var edge: CGFloat
    var bleed: CGFloat

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            guard progress < 1 else {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                return
            }
            let words = size.height - 2 * bleed
            let lines = words > singleLine ? 2 : 1
            let height = words / CGFloat(lines)
            for line in 0..<lines {
                let part = min(1, max(0, progress * Double(lines) - Double(line)))
                guard part > 0 else { continue }
                // The first line takes the bleed above it, the last the bleed below.
                let top = line == 0 ? 0 : bleed + height * CGFloat(line)
                let bottom = line == lines - 1 ? size.height : bleed + height * CGFloat(line + 1)
                // The front runs from out of sight on the left to out of sight on the right.
                let front = CGFloat(part) * (size.width + edge)
                context.fill(Path(CGRect(x: 0, y: top, width: max(0, front - edge), height: bottom - top)),
                             with: .color(.black))
                let fade = CGRect(x: front - edge, y: top, width: edge, height: bottom - top)
                context.fill(Path(fade), with: .linearGradient(
                    Gradient(colors: [.black, .clear]),
                    startPoint: CGPoint(x: fade.minX, y: fade.midY),
                    endPoint: CGPoint(x: fade.maxX, y: fade.midY)))
            }
        }
        .padding(-bleed)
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
