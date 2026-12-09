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
    /// What scrolls up under a page's header, or down past its foot, fades into the paper
    /// instead of stopping at a hard line, as on Today. The scroll area reaches up into the
    /// foot of the header by the fade's height and its content starts that much lower, so at
    /// rest the page sits where it always did and nothing is in the top fade. At the foot the
    /// content keeps some room below it, so scrolled to the end its last line clears the fade.
    /// - Parameter overlap: how far up into the header the scroll area reaches, the fade's
    ///   height unless the header has something drawn low in it, such as its title's rule,
    ///   that scrolled content mustn't pass over half faded.
    func fadesUnderHeader(height: CGFloat = HeaderFade.height, overlap: CGFloat? = nil) -> some View {
        let overlap = overlap ?? height
        return contentMargins(.top, overlap, for: .scrollContent)
            .contentMargins(.bottom, HeaderFade.footRoom, for: .scrollContent)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: height)
                    Color.black
                    LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: HeaderFade.footHeight)
                }
            }
            .padding(.top, -overlap)
    }
}

enum HeaderFade {
    static let height: CGFloat = 28
    /// The header's own room under its title's rule: as far up as content may scroll, so it
    /// has faded away before it reaches the rule.
    static let underRule: CGFloat = 6
    /// The fade under a title's rule: done 14 under the header, where a page's content may
    /// begin (a past day's review), so nothing at rest is in it.
    static let belowRule: CGFloat = 20
    /// Under a header that's only the wordmark, where the title scrolls: the room between
    /// the wordmark and the title, so the fade starts at the wordmark's foot and nothing
    /// scrolls over it.
    static let underWordmark: CGFloat = 17
    /// The fade at a page's foot: Today's.
    static let footHeight: CGFloat = 56
    /// Added under the content, on top of its own bottom padding, to clear the foot's fade.
    static let footRoom: CGFloat = 28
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
