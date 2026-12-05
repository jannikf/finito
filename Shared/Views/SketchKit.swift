import SwiftUI

// The pencil-sketch building blocks of the Finito screens. Sizes, colours and line weights
// follow the drawing code that produced the Finito UI sketches.

// MARK: - Outlines

/// A rounded rectangle drawn by hand: each edge bows a little, as in the sketches.
struct SketchShape: Shape {
    var radius: CGFloat = 13
    var wobble: CGFloat = 0.83

    /// The corners round smoothly when a slip stretches into a card.
    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in b: CGRect) -> Path {
        let x = b.minX, y = b.minY, X = b.maxX, Y = b.maxY, v = wobble
        let r = min(radius, b.width / 2.2, b.height / 2.2)
        var p = Path()
        p.move(to: CGPoint(x: x + r, y: y + v))
        p.addQuadCurve(to: CGPoint(x: X - r, y: y), control: CGPoint(x: b.midX, y: y - v * 1.5))
        p.addQuadCurve(to: CGPoint(x: X, y: y + r), control: CGPoint(x: X - v, y: y - v))
        p.addQuadCurve(to: CGPoint(x: X - v, y: Y - r), control: CGPoint(x: X + v, y: b.midY))
        p.addQuadCurve(to: CGPoint(x: X - r, y: Y - v), control: CGPoint(x: X, y: Y + v))
        p.addQuadCurve(to: CGPoint(x: x + r, y: Y), control: CGPoint(x: b.midX, y: Y + v))
        p.addQuadCurve(to: CGPoint(x: x, y: Y - r), control: CGPoint(x: x, y: Y + v))
        p.addQuadCurve(to: CGPoint(x: x + v, y: y + r), control: CGPoint(x: x - v, y: b.midY))
        p.addQuadCurve(to: CGPoint(x: x + r, y: y + v), control: CGPoint(x: x, y: y))
        p.closeSubpath()
        return p
    }
}

/// One fine pencil contour with a faint close echo, as in the approved notebook screens.
struct PencilStroke<S: Shape>: View {
    let shape: S
    var color: Color = Theme.ink
    var opacity: Double = 0.9
    var width: CGFloat = 1.0

    var body: some View {
        ZStack {
            shape.stroke(color.opacity(min(1, opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            shape.stroke(color.opacity(opacity * 0.18), style: StrokeStyle(lineWidth: width * 0.6, lineCap: .round, lineJoin: .round))
                .rotationEffect(.degrees(0.15))
                .offset(x: 0.3, y: 0.4)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// What scrolls up under a page's header fades into the paper instead of stopping at a
    /// hard line, as on Today. The scroll area reaches up into the foot of the header by the
    /// fade's height and its content starts that much lower, so at rest the page sits where
    /// it always did and nothing is in the fade.
    func fadesUnderHeader() -> some View {
        contentMargins(.top, HeaderFade.height, for: .scrollContent)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: HeaderFade.height)
                    Color.black
                }
            }
            .padding(.top, -HeaderFade.height)
    }
}

enum HeaderFade {
    static let height: CGFloat = 28
}

extension View {
    /// A paper card with a pencil outline: the sketches' fields, cards and sheets.
    func sketchCard(radius: CGFloat = 13, fill: Color = Theme.slip, outline: Bool = true, strength: Double = 0.9) -> some View {
        background {
            SketchShape(radius: radius).fill(fill)
                .overlay { if outline { PencilStroke(shape: SketchShape(radius: radius), opacity: strength) } }
        }
    }
}

// MARK: - Rules

/// The fine pencil rule between rows.
struct SketchRule: View {
    var opacity: Double = 0.75

    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            p.move(to: CGPoint(x: 0, y: 1))
            p.addQuadCurve(to: CGPoint(x: size.width, y: 1.38), control: CGPoint(x: size.width / 2, y: 0.2))
            ctx.stroke(p, with: .color(Theme.rule.opacity(opacity)), lineWidth: 0.84)
            if size.width > 45 {
                var q = Path()
                q.move(to: CGPoint(x: 3, y: 2))
                q.addLine(to: CGPoint(x: size.width - 2, y: 1.78))
                ctx.stroke(q, with: .color(Theme.rule.opacity(opacity * 0.28)), lineWidth: 0.55)
            }
        }
        .frame(height: 3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Pigment

/// Coloured-pencil fill: flat pigment with short pale grain strokes, as on the red controls.
struct Pigment<S: Shape>: View {
    let shape: S
    var color: Color = Theme.pomodoro

    var body: some View {
        shape.fill(color)
            .overlay {
                Canvas { ctx, size in
                    var seed: UInt64 = 331 &+ UInt64(size.width * 13 + size.height * 19)
                    func next() -> UInt64 { seed = 1664525 &* seed &+ 1013904223; return seed }
                    // Every grain in one path, stroked once.
                    var grain = Path()
                    for _ in 0..<Int(size.width * 1.8) {
                        let x = CGFloat(next() % 997) / 997 * size.width
                        let y = CGFloat(next() % 991) / 991 * size.height
                        let length = 1.2 + CGFloat(next() % 41) / 12
                        grain.move(to: CGPoint(x: x, y: y))
                        grain.addLine(to: CGPoint(x: x + length, y: y - length * 0.53))
                    }
                    ctx.stroke(grain, with: .color(Theme.ivory.opacity(0.18)), lineWidth: 0.45)
                }
                .clipShape(shape)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Glyphs

/// The hand-drawn icons of the sketches, drawn in a unit square.
enum SketchGlyphKind {
    case plus, close, back, right, check, settings, pin, pinFilled, trash, eraser, grip, sunset
}

struct SketchGlyph: View {
    let kind: SketchGlyphKind
    var size: CGFloat = 22
    var color: Color = Theme.ink

    var body: some View {
        Canvas { ctx, canvas in
            let s = canvas.width
            func line(_ pts: [(CGFloat, CGFloat)], _ weight: CGFloat = 1.55) {
                var p = Path()
                p.addLines(pts.map { CGPoint(x: $0.0 * s, y: $0.1 * s) })
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            }
            func dot(_ a: CGFloat, _ b: CGFloat, _ r: CGFloat = 0.06) {
                ctx.fill(Path(ellipseIn: CGRect(x: (a - r) * s, y: (b - r) * s, width: 2 * r * s, height: 2 * r * s)), with: .color(color))
            }
            switch kind {
            case .plus:
                line([(0.19, 0.5), (0.80, 0.49)], 2.1); line([(0.50, 0.18), (0.49, 0.81)], 2.1)
            case .close:
                line([(0.22, 0.22), (0.76, 0.76)]); line([(0.77, 0.2), (0.22, 0.78)])
            case .back:
                line([(0.62, 0.17), (0.32, 0.5), (0.62, 0.82)])
            case .right:
                line([(0.39, 0.17), (0.69, 0.5), (0.39, 0.82)])
            case .check:
                line([(0.17, 0.5), (0.39, 0.7), (0.84, 0.25)], 2.35)
            case .settings:
                for (row, knob) in [(0.23, 0.34), (0.5, 0.64), (0.77, 0.45)] as [(CGFloat, CGFloat)] {
                    line([(0.10, row), (0.90, row)], 1.0); dot(knob, row, 0.10)
                }
            case .pin, .pinFilled:
                let outline: [(CGFloat, CGFloat)] = [(0.27, 0.12), (0.73, 0.12), (0.63, 0.25), (0.65, 0.5), (0.79, 0.62),
                                                      (0.21, 0.62), (0.35, 0.5), (0.37, 0.23), (0.27, 0.12)]
                if kind == .pinFilled {
                    var p = Path(); p.addLines(outline.map { CGPoint(x: $0.0 * s, y: $0.1 * s) }); p.closeSubpath()
                    ctx.fill(p, with: .color(color))
                }
                line(outline); line([(0.50, 0.62), (0.49, 0.95)])
            case .trash:
                line([(0.23, 0.29), (0.29, 0.9), (0.71, 0.87), (0.78, 0.28)]); line([(0.15, 0.26), (0.86, 0.25)])
                line([(0.36, 0.23), (0.41, 0.11), (0.61, 0.12), (0.66, 0.23)])
                line([(0.42, 0.39), (0.43, 0.72)]); line([(0.59, 0.39), (0.58, 0.72)])
            case .eraser:
                // A little slanted rubber, drawn with the same pencil as the task circles.
                line([(0.15, 0.60), (0.50, 0.17), (0.88, 0.47), (0.55, 0.88),
                      (0.36, 0.88), (0.15, 0.60)], 1.25)
                line([(0.34, 0.37), (0.71, 0.67)], 1.0)
                line([(0.35, 0.91), (0.87, 0.91)], 0.9)
            case .sunset:
                // Half a sun sitting on the horizon, with short rays: today.
                var sun = Path()
                sun.addArc(center: CGPoint(x: 0.5 * s, y: 0.7 * s), radius: 0.24 * s,
                           startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                ctx.stroke(sun, with: .color(color), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                line([(0.06, 0.7), (0.94, 0.7)], 1.5)
                line([(0.2, 0.85), (0.8, 0.85)], 1.1)
                line([(0.5, 0.12), (0.5, 0.28)], 1.4)
                line([(0.17, 0.27), (0.27, 0.37)], 1.4)
                line([(0.83, 0.27), (0.73, 0.37)], 1.4)
                line([(0.04, 0.52), (0.16, 0.54)], 1.3)
                line([(0.96, 0.52), (0.84, 0.54)], 1.3)
            case .grip:
                for y in [0.28, 0.5, 0.72] as [CGFloat] { dot(0.38, y); dot(0.63, y) }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Tick-off circle

/// Gazza's sun flourish: a pencilled gold centre and three tapered brush rays
/// at the upper right. `rays` draws the brush marks in a quick stagger, base to tip.
struct SketchSun: View, Animatable {
    var size: CGFloat
    var rays: CGFloat = 1

    nonisolated var animatableData: CGFloat {
        get { rays }
        set { rays = newValue }
    }

    static let rayColor = Color(red: 0.894, green: 0.631, blue: 0.149)
    static let drawDuration = 0.15

    var body: some View {
        ZStack {
            PencilStroke(shape: Circle(), color: Theme.ink, opacity: 1, width: size > 24 ? 1.6 : 1.4)
                .frame(width: size, height: size)
            Canvas { context, box in
                // A 64-unit artboard with a 32-unit centre matches the approved #9 study.
                let transform = CGAffineTransform(scaleX: box.width / 64, y: box.height / 64)
                let outlines: [Path] = [
                    Path { p in
                        p.move(to: CGPoint(x: 43, y: 14))
                        p.addCurve(to: CGPoint(x: 48.1, y: 4), control1: CGPoint(x: 41.4, y: 6), control2: CGPoint(x: 46.5, y: 1.9))
                        p.addCurve(to: CGPoint(x: 43, y: 14), control1: CGPoint(x: 50, y: 7), control2: CGPoint(x: 46, y: 12))
                        p.closeSubpath()
                    },
                    Path { p in
                        p.move(to: CGPoint(x: 48, y: 19))
                        p.addCurve(to: CGPoint(x: 58.2, y: 12.2), control1: CGPoint(x: 51.3, y: 11.1), control2: CGPoint(x: 57.6, y: 9.5))
                        p.addCurve(to: CGPoint(x: 48, y: 19), control1: CGPoint(x: 58.2, y: 15.1), control2: CGPoint(x: 52, y: 18.9))
                        p.closeSubpath()
                    },
                    Path { p in
                        p.move(to: CGPoint(x: 50.1, y: 24.7))
                        p.addCurve(to: CGPoint(x: 62.2, y: 24), control1: CGPoint(x: 57, y: 20.5), control2: CGPoint(x: 63, y: 21.3))
                        p.addCurve(to: CGPoint(x: 50.1, y: 24.7), control1: CGPoint(x: 61.2, y: 26.4), control2: CGPoint(x: 54.3, y: 26.8))
                        p.closeSubpath()
                    }
                ]
                let strokes: [Path] = [
                    Path { p in
                        p.move(to: CGPoint(x: 43.2, y: 13.2))
                        p.addCurve(to: CGPoint(x: 47.4, y: 4), control1: CGPoint(x: 43.3, y: 10.5), control2: CGPoint(x: 47.1, y: 6))
                    },
                    Path { p in
                        p.move(to: CGPoint(x: 48.5, y: 18.5))
                        p.addCurve(to: CGPoint(x: 57.4, y: 12.2), control1: CGPoint(x: 52, y: 16.9), control2: CGPoint(x: 55.8, y: 13))
                    },
                    Path { p in
                        p.move(to: CGPoint(x: 50.5, y: 25))
                        p.addCurve(to: CGPoint(x: 61.2, y: 23.5), control1: CGPoint(x: 54, y: 24), control2: CGPoint(x: 58, y: 23))
                    }
                ]
                for index in outlines.indices {
                    // Each mark takes 84 ms; starts are staggered by 33 ms. All finish at 150 ms.
                    let progress = min(1, max(0, (rays - CGFloat(index) * 0.22) / 0.56))
                    guard progress > 0 else { continue }
                    var brush = context
                    if progress < 1 {
                        let mask = strokes[index].trimmedPath(from: 0, to: progress)
                            .strokedPath(StrokeStyle(lineWidth: 8, lineCap: .round))
                            .applying(transform)
                        brush.clip(to: mask)
                    }
                    brush.fill(outlines[index].applying(transform), with: .color(Self.rayColor))
                }
            }
            .frame(width: size * 2, height: size * 2)
            .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A small filled sun, as finished tasks fly to today's sun in the header.
struct SketchFlyingSun: View {
    var size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Theme.butter).frame(width: size, height: size)
            SketchSun(size: size)
        }
        .frame(width: size, height: size)
    }
}

/// The round tick-off target. Finished, it fills with Limone and gets a pencilled tick.
struct SketchCheck: View {
    var size: CGFloat = 20
    var done = false
    var highlighted = false
    var lineWidth: CGFloat? = nil

    var body: some View {
        ZStack {
            if done { Circle().fill(Theme.butter) }
            PencilStroke(shape: Circle(), color: highlighted ? Theme.accent : Theme.ink, opacity: 1,
                         width: lineWidth ?? (done ? 1.4 : 1.6))
            if done {
                SketchGlyph(kind: .check, size: size * 0.66, color: Color(red: 0.165, green: 0.114, blue: 0.09))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Buttons

/// The sketches' buttons: Pomodoro pigment for the main action, pale paper with a pencil
/// outline for the others.
struct SketchButtonStyle: ButtonStyle {
    var primary = true
    var height: CGFloat = 46
    var fontSize: CGFloat = 16.5

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.text(fontSize, .semibold))
            .foregroundStyle(primary ? Color(red: 1, green: 0.98, blue: 0.945) : Theme.ink)
            .lineLimit(1)
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.horizontal, 10)
            .background {
                if primary {
                    Pigment(shape: SketchShape(radius: 14))
                } else {
                    SketchShape(radius: 13).fill(Theme.slip)
                        .overlay { PencilStroke(shape: SketchShape(radius: 13)) }
                }
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

// MARK: - Toggle

/// A pigment toggle: a red track when on, a pale sand track when off.
struct SketchToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Pigment(shape: SketchShape(radius: 12), color: configuration.isOn ? Theme.pomodoro : Theme.toggleOff)
                    .overlay { PencilStroke(shape: SketchShape(radius: 12), opacity: 0.64) }
                Circle().fill(Theme.slip)
                    .overlay { PencilStroke(shape: Circle(), opacity: 1, width: 0.85) }
                    .frame(width: 19, height: 19)
                    .padding(3)
            }
            .frame(width: 46, height: 25)
            .animation(.snappy(duration: 0.2), value: configuration.isOn)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

// MARK: - Slider

/// A pencilled slider: a fine rule, filled red up to a Limone knob.
struct SketchSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0.05

    var body: some View {
        GeometryReader { g in
            let span = range.upperBound - range.lowerBound
            let progress = CGFloat((value - range.lowerBound) / span)
            let x = 7 + (g.size.width - 14) * progress
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.rule).frame(height: 3)
                Capsule().fill(Theme.pomodoro).frame(width: max(0, x), height: 3)
                Circle().fill(Theme.butter)
                    .overlay { PencilStroke(shape: Circle(), opacity: 1, width: 1.1) }
                    .frame(width: 14, height: 14)
                    .offset(x: x - 7)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let p = min(max((drag.location.x - 7) / max(1, g.size.width - 14), 0), 1)
                let raw = range.lowerBound + Double(p) * span
                value = min(max((raw / step).rounded() * step, range.lowerBound), range.upperBound)
            })
        }
        .frame(height: 20)
        .accessibilityElement()
        .accessibilityValue(Text(value, format: .number.precision(.fractionLength(0...2))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + step, range.upperBound)
            case .decrement: value = max(value - step, range.lowerBound)
            @unknown default: break
            }
        }
    }
}

// MARK: - Page header

/// A page title in bold notebook type, an optional back chevron and a red trailing action,
/// over a pencil rule.
struct SketchNavHeader: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    /// What the back control says, and its name for VoiceOver: "Back", or where it leads.
    var backTitle: LocalizedStringKey = "Back"
    var trailing: (title: String, action: () -> Void)? = nil
    var inset: CGFloat = 23
    var inlineTitle = false
    var showsWordmark = true

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 10) {
                if let back {
                    Button(action: back) {
                        HStack(spacing: 4) {
                            SketchGlyph(kind: .back, size: 18)
                            if !inlineTitle { Text(backTitle).font(Theme.text(14, .medium)) }
                        }
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(backTitle)
                }
                // Next to "‹ Back" the wordmark would read as part of the link.
                if showsWordmark && back == nil {
                    Image(decorative: "FinitoWordmark")
                        .resizable().scaledToFit()
                        .frame(width: 91, height: 38)
                        .accessibilityHidden(true)
                }
                if inlineTitle {
                    Rectangle().fill(Theme.rule).frame(width: 1, height: 36)
                    NotebookTitle(title: title, size: 26)
                }
                Spacer(minLength: 8)
                if let trailing {
                    Button(trailing.title, action: trailing.action)
                        .buttonStyle(.plain)
                        .font(Theme.text(15, .semibold))
                        .foregroundStyle(Theme.doneText)
                        .frame(minHeight: 44)
                }
            }
            if !inlineTitle { VStack(alignment: .leading, spacing: 7) {
                NotebookTitle(title: title, size: 34)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.text(14, .medium))
                        .foregroundStyle(Theme.faded)
                }
            } }
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, inset)
        .padding(.bottom, 6)
    }
}

/// A small bold section label above a card.
struct SketchSectionLabel: View {
    let title: String
    var body: some View {
        Text(title)
            .font(Theme.text(14, .bold))
            .foregroundStyle(Theme.faded)
            .padding(.leading, 2)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Archive rows

/// A finished task: a Limone tick, the title struck through in pencil, and the time.
struct ArchivedTaskRow: View {
    let title: String
    let time: Date
    var size: CGFloat = 17
    var showsRule = true
    var verticalPadding: CGFloat = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                SketchCheck(size: 20, done: true)
                Text(title)
                    .font(Theme.text(size, .medium))
                    .foregroundStyle(Theme.ink)
                    .strikethrough(true, color: Theme.ink.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(time, format: .dateTime.hour().minute())
                    .font(Theme.text(14))
                    .foregroundStyle(Theme.faded)
            }
            .padding(.vertical, verticalPadding)
            if showsRule { SketchRule(opacity: 0.55).padding(.leading, 36) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), done")
        .accessibilityValue(time.formatted(.dateTime.hour().minute()))
    }
}
