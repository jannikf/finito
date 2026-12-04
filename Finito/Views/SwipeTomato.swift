import SwiftUI

/// A complete little illustration, deformed by the finger rather than frame-swapped.
/// Interpolating both values also lets a cancelled swipe un-squash smoothly.
struct SwipeTomato: View, Animatable {
    var progress: CGFloat
    var burst: CGFloat
    var reduceMotion: Bool

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, burst) }
        set { progress = newValue.first; burst = newValue.second }
    }

    private static let leaf = Color(red: 0.29, green: 0.40, blue: 0.16)
    private static let darkRed = Color(red: 0.65, green: 0.12, blue: 0.10)

    var body: some View {
        Canvas { context, size in
            let p = min(1, max(0, progress)), b = min(1, max(0, burst))
            let reveal = min(1, p / 0.12)
            let fade = 1 - max(0, (b - 0.4) / 0.6)
            let squash = reduceMotion ? 0 : p
            let base = CGPoint(x: size.width * 0.5, y: size.height * 0.74)
            let w = size.width * (0.54 + 0.29 * squash + (reduceMotion ? 0 : 0.08 * b))
            let h = size.height * (0.47 - 0.29 * squash) * (1 - (reduceMotion ? 0 : 0.75 * b))
            let rect = CGRect(x: base.x - w / 2, y: base.y - h, width: w, height: h)
            let fruit = tomato(in: rect)
            context.opacity = reveal * fade

            // Pigment, a pencil contour and fixed grain keep the notebook character.
            context.fill(fruit, with: .linearGradient(
                Gradient(colors: [Theme.pomodoro, Self.darkRed]),
                startPoint: rect.origin, endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
            context.stroke(fruit, with: .color(Theme.toast.opacity(0.75)),
                           style: StrokeStyle(lineWidth: 0.9, lineJoin: .round))
            context.drawLayer { grain in
                grain.clip(to: fruit)
                for i in 0..<90 {
                    // Fixed coordinates: the grain compresses with the skin, never flickers.
                    let x = rect.minX + CGFloat((i * 37 + 11) % 101) / 100 * rect.width
                    let y = rect.minY + CGFloat((i * 61 + 7) % 103) / 102 * rect.height
                    let dot = CGRect(x: x, y: y, width: i.isMultiple(of: 3) ? 1.1 : 0.6, height: 0.6)
                    grain.fill(Path(ellipseIn: dot), with: .color(Theme.ivory.opacity(0.14)))
                }
            }
            var shine = Path()
            shine.move(to: CGPoint(x: rect.minX + w * 0.18, y: rect.minY + h * 0.43))
            shine.addQuadCurve(to: CGPoint(x: rect.minX + w * 0.35, y: rect.minY + h * 0.2),
                               control: CGPoint(x: rect.minX + w * 0.18, y: rect.minY + h * 0.22))
            context.stroke(shine, with: .color(Theme.ivory.opacity(0.5 * (1 - b))),
                           style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

            // The calyx is a separate drawing: it tips instead of stretching with the skin.
            context.drawLayer { stem in
                stem.opacity *= 1 - b
                stem.translateBy(x: base.x + 3 * squash, y: rect.minY + h * 0.08)
                stem.rotate(by: .degrees(Double(squash) * 24))
                let r = size.width * 0.12
                var leaves = Path()
                for i in 0..<10 {
                    let angle = Double(i) * .pi / 5 - .pi / 2
                    let reach = i.isMultiple(of: 2) ? r : r * 0.27
                    let point = CGPoint(x: cos(angle) * reach, y: sin(angle) * reach * 0.58)
                    if i == 0 { leaves.move(to: point) } else { leaves.addLine(to: point) }
                }
                leaves.closeSubpath()
                stem.fill(leaves, with: .color(Self.leaf))
                stem.stroke(leaves, with: .color(Theme.toast.opacity(0.55)), lineWidth: 0.6)
                var stalk = Path()
                stalk.move(to: .zero)
                stalk.addQuadCurve(to: CGPoint(x: 2, y: -r * 0.8), control: CGPoint(x: -1, y: -r * 0.5))
                stem.stroke(stalk, with: .color(Self.leaf), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }

            // Tiny beads appear under pressure; a few droplets and seeds escape on release.
            if !reduceMotion {
                let pressure = max(0, (p - 0.62) / 0.38)
                for i in 0..<7 {
                    let angle = [-2.85, -2.35, -1.7, -0.8, -0.25, 0.35, 2.7][i]
                    let travel = sin(Double(b) * .pi / 2)
                    let distance = size.width * (0.31 + (0.12 + Double(i % 3) * 0.025) * travel)
                    let x = base.x + cos(angle) * distance
                    let y = base.y - h * 0.2 + sin(angle) * distance * 0.65
                        + size.height * 0.13 * b * b
                    let seed = i == 1 || i == 3
                    let visibility = b > 0 ? 1 - b : (seed ? 0 : pressure * 0.6)
                    var drop = context
                    drop.opacity = reveal * visibility
                    drop.translateBy(x: x, y: y)
                    drop.rotate(by: .radians(angle + Double(b) * 1.8))
                    let length: CGFloat = seed ? 2.8 : 2.6 + 2.4 * b
                    let shape = Path(ellipseIn: CGRect(x: -length / 2, y: -1, width: length, height: seed ? 1.4 : 2.1))
                    drop.fill(shape, with: .color(seed ? Theme.butter : Theme.pomodoro))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Broad lobes and an almost flat underside remain readable at regular-row size.
    private func tomato(in r: CGRect) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height)
        }
        var path = Path()
        path.move(to: pt(0.5, 0.08))
        path.addCurve(to: pt(0.02, 0.5), control1: pt(0.15, -0.12), control2: pt(-0.02, 0.2))
        path.addCurve(to: pt(0.3, 0.96), control1: pt(0.01, 0.78), control2: pt(0.12, 0.96))
        path.addCurve(to: pt(0.72, 0.96), control1: pt(0.43, 1.02), control2: pt(0.6, 1.02))
        path.addCurve(to: pt(0.98, 0.5), control1: pt(0.91, 0.96), control2: pt(1.01, 0.78))
        path.addCurve(to: pt(0.5, 0.08), control1: pt(1.02, 0.18), control2: pt(0.82, -0.12))
        path.closeSubpath()
        return path
    }
}
