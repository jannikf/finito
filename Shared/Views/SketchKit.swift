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

/// A pencil stroke drawn in three passes: a firm line, then two lighter strokes that wander
/// off it a little, as when a contour is gone over again by hand.
struct PencilStroke<S: Shape>: View {
    let shape: S
    var color: Color = Theme.ink
    var opacity: Double = 0.9
    var width: CGFloat = 1.3

    var body: some View {
        ZStack {
            shape.stroke(color.opacity(min(1, opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            shape.stroke(color.opacity(opacity * 0.42), style: StrokeStyle(lineWidth: width * 0.7, lineCap: .round, lineJoin: .round))
                .rotationEffect(.degrees(0.35))
                .offset(x: 0.9, y: 1.3)
            shape.stroke(color.opacity(opacity * 0.28), style: StrokeStyle(lineWidth: width * 0.5, lineCap: .round, lineJoin: .round))
                .scaleEffect(1.006)
                .rotationEffect(.degrees(-0.3))
                .offset(x: -0.7, y: -0.5)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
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

extension View {
    /// Frosted glass with a pencil outline: whatever `backdrop` draws shows through, heavily
    /// blurred, under a light paper tint. The Up Next card puts Gazza's portrait there.
    func glassCard<Backdrop: View>(radius: CGFloat = 17, tint: Color = Theme.slip,
                                   @ViewBuilder backdrop: () -> Backdrop = { EmptyView() }) -> some View {
        let shape = SketchShape(radius: radius)
        let behind = backdrop()
        return background {
            ZStack {
                shape.fill(tint)
                    .overlay {
                        behind
                            .blur(radius: 14)
                            .opacity(0.9)
                    }
                    .clipShape(shape)
                shape.fill(tint.opacity(0.28))
                // A soft light catching the top edge, as on glass.
                shape.stroke(LinearGradient(colors: [.white.opacity(0.8), .white.opacity(0)],
                                            startPoint: .top, endPoint: .center), lineWidth: 1.2)
                    .padding(1.5)
                PencilStroke(shape: shape)
            }
            .shadow(color: Theme.ink.opacity(0.12), radius: 10, y: 6)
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
    var color: Color = Theme.tray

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
    case plus, close, back, right, check, settings, pin, pinFilled, trash, grip, sunset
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
                Pigment(shape: SketchShape(radius: 12), color: configuration.isOn ? Theme.tray : Theme.toggleOff)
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
                Capsule().fill(Theme.tray).frame(width: max(0, x), height: 3)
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

/// A page title in heavy rounded type, an optional back chevron and a red trailing action,
/// over a pencil rule.
struct SketchNavHeader: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    var trailing: (title: String, action: () -> Void)? = nil
    var inset: CGFloat = 23

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                if let back {
                    Button(action: back) { SketchGlyph(kind: .back, size: 23) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Back")
                        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 6 }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Theme.text(29, .heavy))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    if let subtitle {
                        Text(subtitle)
                            .font(Theme.text(14, .medium))
                            .foregroundStyle(Theme.faded)
                    }
                }
                Spacer(minLength: 8)
                if let trailing {
                    Button(trailing.title, action: trailing.action)
                        .buttonStyle(.plain)
                        .font(Theme.text(15, .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.bottom, 12)
            SketchRule(opacity: 0.62)
        }
        .padding(.horizontal, inset)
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

// MARK: - Tray

/// The big tray drawing for today's card: empty, or full of ticked tiles once something is done.
struct TrayIllustration: View {
    var filled: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The sketches' own art: the empty tray, or the tray with its ticked tiles.
        Image(decorative: filled ? "TrayFilled" : "TrayEmpty")
            .resizable()
            .scaledToFit()
            .id(filled)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
            .accessibilityHidden(true)
    }
}

/// A day on the week strip: a ticked Limone tile when something was done, or a faint
/// pencil outline when nothing was.
struct DoneTile: View {
    let done: Bool
    var size: CGFloat = 26

    var body: some View {
        let shape = SketchShape(radius: size * 0.2, wobble: 0.6)
        ZStack {
            if done {
                Pigment(shape: shape, color: Theme.butter)
                PencilStroke(shape: shape, opacity: 1, width: 1.2)
                SketchGlyph(kind: .check, size: size * 0.6, color: Color(red: 0.165, green: 0.114, blue: 0.09))
            } else {
                shape.stroke(Theme.rule, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            }
        }
        .frame(width: size, height: size)
        .rotationEffect(.degrees(done ? -5 : 0))
        .accessibilityHidden(true)
    }
}

// MARK: - Archive rows

/// A finished task: a Limone tick, the title struck through in pencil, and the time.
struct ArchivedTaskRow: View {
    let title: String
    let time: Date
    var size: CGFloat = 17
    var showsRule = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                SketchCheck(size: 20, done: true)
                Text(title)
                    .font(Theme.text(size, .medium))
                    .foregroundStyle(Theme.ink)
                    .overlay(alignment: .leading) {
                        GeometryReader { g in
                            Path { p in
                                p.move(to: CGPoint(x: 0, y: g.size.height * 0.55))
                                p.addLine(to: CGPoint(x: g.size.width + 1, y: g.size.height * 0.5))
                            }
                            .stroke(Theme.ink.opacity(0.65), lineWidth: 1.08)
                        }
                    }
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(time, format: .dateTime.hour().minute())
                    .font(Theme.text(14))
                    .foregroundStyle(Theme.faded)
            }
            .padding(.vertical, 10)
            if showsRule { SketchRule(opacity: 0.55).padding(.leading, 36) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), done")
    }
}
