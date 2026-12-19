import SwiftUI

/// The hand-drawn icons of the sketches, drawn in a unit square.
enum SketchGlyphKind {
    case plus, close, back, right, check, settings, pin, pinFilled, grip, completedPage, repeats, home, bell, plan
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
                line(SketchTick.points, SketchTick.weight)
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
            case .completedPage:
                // A notebook page with its corner folded over and a tick on it: the finished
                // tasks. Square, so it isn't taken for the round Done button.
                line([(0.20, 0.10), (0.63, 0.09), (0.83, 0.29), (0.82, 0.91), (0.19, 0.90), (0.20, 0.10)], 1.5)
                line([(0.63, 0.09), (0.64, 0.29), (0.83, 0.29)], 1.2)
                line([(0.33, 0.58), (0.46, 0.71), (0.70, 0.44)], 1.8)
            case .home:
                // A little house: the first page, Today.
                line([(0.10, 0.50), (0.50, 0.15), (0.90, 0.50)], 1.6)
                line([(0.22, 0.41), (0.22, 0.86), (0.78, 0.86), (0.78, 0.41)], 1.5)
                line([(0.42, 0.86), (0.42, 0.63), (0.58, 0.63), (0.58, 0.86)], 1.3)
            case .bell:
                // A little bell: the task comes from Apple Reminders.
                let weight: CGFloat = size < 16 ? 1.25 : 1.5
                var dome = Path()
                dome.move(to: CGPoint(x: 0.25 * s, y: 0.70 * s))
                dome.addCurve(to: CGPoint(x: 0.5 * s, y: 0.17 * s),
                              control1: CGPoint(x: 0.27 * s, y: 0.38 * s), control2: CGPoint(x: 0.33 * s, y: 0.18 * s))
                dome.addCurve(to: CGPoint(x: 0.75 * s, y: 0.71 * s),
                              control1: CGPoint(x: 0.67 * s, y: 0.17 * s), control2: CGPoint(x: 0.74 * s, y: 0.39 * s))
                ctx.stroke(dome, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round))
                line([(0.13, 0.72), (0.87, 0.71)], weight)
                dot(0.5, 0.85, 0.075)
            case .plan:
                // A little calendar page on two rings, a few days pencilled in: plan this task.
                let weight: CGFloat = size < 16 ? 1.25 : 1.5
                line([(0.15, 0.25), (0.86, 0.24), (0.85, 0.87), (0.14, 0.86), (0.15, 0.25)], weight)
                line([(0.15, 0.42), (0.85, 0.41)], weight * 0.8)
                line([(0.34, 0.12), (0.34, 0.31)], weight)
                line([(0.66, 0.11), (0.66, 0.30)], weight)
                let r: CGFloat = size < 16 ? 0.055 : 0.048
                for (x, y) in [(0.33, 0.58), (0.5, 0.58), (0.67, 0.58), (0.33, 0.73), (0.5, 0.73)] as [(CGFloat, CGFloat)] {
                    dot(x, y, r)
                }
            case .grip:
                for y in [0.28, 0.5, 0.72] as [CGFloat] { dot(0.38, y); dot(0.63, y) }
            case .repeats:
                // Two arcs chasing each other round, each with an arrowhead: comes back.
                let weight: CGFloat = size < 16 ? 1.3 : 1.5
                for (from, to) in [(200.0, 330.0), (20.0, 150.0)] {
                    var arc = Path()
                    arc.addArc(center: CGPoint(x: 0.5 * s, y: 0.5 * s), radius: 0.32 * s,
                               startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false)
                    ctx.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round))
                    let tip: CGFloat = to * .pi / 180
                    let tipX: CGFloat = 0.5 + 0.32 * cos(tip)
                    let tipY: CGFloat = 0.5 + 0.32 * sin(tip)
                    // The arrowhead points along the arc, the way it turns.
                    let along: CGFloat = tip + .pi / 2
                    for side: CGFloat in [-0.6, 0.6] {
                        let back: CGFloat = along + .pi + side
                        let endX: CGFloat = tipX + 0.17 * cos(back)
                        let endY: CGFloat = tipY + 0.17 * sin(back)
                        line([(endX, endY), (tipX, tipY)], weight)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Tick-off circle

/// The pencilled tick, drawn up to `progress`: the short stroke, then the long one. At 1 it's
/// the `.check` glyph exactly, so a tick drawn on finishing matches the ones in Done.
struct SketchTick: View, Animatable {
    var size: CGFloat
    var progress: CGFloat = 1
    var color: Color = SketchTick.ink

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    static let points: [(CGFloat, CGFloat)] = [(0.17, 0.5), (0.39, 0.7), (0.84, 0.25)]
    static let weight: CGFloat = 2.35
    /// Dark on the Limone fill, in light mode and dark.
    static let ink = Color(red: 0.165, green: 0.114, blue: 0.09)
    /// How long the tick takes to draw on finishing.
    static let drawDuration = 0.18

    var body: some View {
        Canvas { ctx, canvas in
            guard progress > 0 else { return }
            let s = canvas.width
            var tick = Path()
            tick.addLines(Self.points.map { CGPoint(x: $0.0 * s, y: $0.1 * s) })
            ctx.stroke(progress >= 1 ? tick : tick.trimmedPath(from: 0, to: progress), with: .color(color),
                       style: StrokeStyle(lineWidth: Self.weight, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A pencilled gold centre with eight tapered brush rays around the full circle.
/// `rays` draws each mark base to tip in a quick clockwise stagger.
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
                // Preserve the painted shape of the flourish, distributed around the sun.
                let unit = box.width / 64
                let lengths: [CGFloat] = [1, 0.94, 1.03, 0.96, 1, 0.95, 1.02, 0.97]
                for index in lengths.indices {
                    // 66 ms strokes, starting 12 ms apart: the full ring finishes in 150 ms.
                    let progress = min(1, max(0, (rays - CGFloat(index) * 0.08) / 0.44))
                    guard progress > 0 else { continue }
                    let angle = CGFloat(index) * .pi / 4
                    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        let dx = x - 32
                        let dy = (y - 32) * lengths[index]
                        return CGPoint(x: box.width / 2 + (dx * cos(angle) - dy * sin(angle)) * unit,
                                       y: box.height / 2 + (dx * sin(angle) + dy * cos(angle)) * unit)
                    }
                    var outline = Path()
                    outline.move(to: point(31.3, 11))
                    outline.addCurve(to: point(33.3, 3.1),
                                     control1: point(28.8, 7.2), control2: point(30.9, 1.9))
                    outline.addCurve(to: point(31.3, 11),
                                     control1: point(36.1, 4.7), control2: point(34, 9))
                    outline.closeSubpath()
                    var brush = context
                    if progress < 1 {
                        var stroke = Path()
                        stroke.move(to: point(31.9, 10.8))
                        stroke.addCurve(to: point(33, 3.4),
                                        control1: point(32.4, 8.5), control2: point(33, 6))
                        let mask = stroke.trimmedPath(from: 0, to: progress)
                            .strokedPath(StrokeStyle(lineWidth: 8 * unit, lineCap: .round))
                        brush.clip(to: mask)
                    }
                    brush.fill(outline, with: .color(Self.rayColor))
                }
            }
            // Keep the full ring inside the row's left edge even during the 1.12× pop.
            .frame(width: size * 1.7, height: size * 1.7)
            .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
