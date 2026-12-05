import SwiftUI

/// A deleted task on its way into the bin in Today's corner.
struct BinFlight: Identifiable {
    let id: UUID
    let title: String
    /// The Up Next card, whose title is larger.
    let large: Bool
    let from: CGRect
    let to: CGRect

    func offsetBy(dx: CGFloat, dy: CGFloat) -> BinFlight {
        BinFlight(id: id, title: title, large: large,
                  from: from.offsetBy(dx: dx, dy: dy), to: to.offsetBy(dx: dx, dy: dy))
    }
}

/// The swiped task as a paper slip: it's scrunched up into a ball where it was, and the ball
/// is tossed in an arc into the mouth of the bin.
struct FallingSlipView: View {
    let flight: BinFlight
    var onLanded: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        Color.clear
            .modifier(CrumpleAndToss(progress: progress, flight: flight))
            .onAppear {
                // Linear: each phase eases itself (`ramp`).
                withAnimation(.linear(duration: 0.85)) {
                    progress = 1
                } completion: {
                    onLanded()
                }
            }
            .accessibilityHidden(true)
    }
}

/// 0 to 1 across `from...to` of the timeline, eased at both ends.
private func ramp(_ value: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
    let t = min(1, max(0, (value - from) / (to - from)))
    return t * t * (3 - 2 * t)
}

private struct CrumpleAndToss: ViewModifier, Animatable {
    var progress: CGFloat
    let flight: BinFlight

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    private static let ball: CGFloat = 30

    func body(content: Content) -> some View {
        // From the part of the row still on screen: by the time it's deleted the swipe has
        // carried most of it off the left edge.
        let left = max(flight.from.minX, 12)
        let from = CGRect(x: left, y: flight.from.minY,
                          width: max(flight.from.maxX - left, 90), height: flight.from.height)
        let height = min(from.height, flight.large ? 84 : 50)

        // Phase one: the slip scrunches up, in two squeezes, into a ball where it was.
        let squeeze = ramp(progress, 0, 0.3)
        let wobble = sin(squeeze * .pi * 3) * (1 - squeeze) * 9
        let slipW = from.width + (Self.ball - from.width) * squeeze
        let slipH = height + (Self.ball - height) * squeeze
        let becomeBall = ramp(progress, 0.2, 0.32)

        // Phase two: a toss in an arc and a drop into the bin.
        // Not eased in: it leaves the moment it's a ball. The parabola below does the easing.
        let toss = min(1, max(0, (progress - 0.32) / 0.68))
        let a = CGPoint(x: from.midX, y: from.midY)
        let b = CGPoint(x: flight.to.midX, y: flight.to.minY + flight.to.height * 0.36)
        let arc: CGFloat = 30
        let x = a.x + (b.x - a.x) * toss
        // A quick hop up, then falling faster and faster: a parabola over a straight line.
        let y = a.y + (b.y - a.y) * toss * toss - arc * sin(.pi * min(1, toss * 2.2))
        let ballScale = 1 - 0.45 * ramp(progress, 0.8, 1)
        let sink = ramp(progress, 0.92, 1)

        return ZStack {
            slip(width: slipW, height: slipH)
                .rotationEffect(.degrees(wobble))
                .opacity(1 - becomeBall)
            CrumpledBall()
                .frame(width: Self.ball, height: Self.ball)
                .rotationEffect(.degrees(-40 * becomeBall + 460 * toss))
                .scaleEffect((0.7 + 0.3 * becomeBall) * ballScale)
                .opacity(becomeBall * (1 - sink))
        }
        .position(x: x, y: y)
    }

    private func slip(width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Text(flight.title)
            .font(flight.large ? Theme.text(24, .semibold) : Theme.text(17, .medium))
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(width: width, height: height, alignment: .leading)
            .clipped()
            .background(shape.fill(Theme.slip))
            .overlay(shape.strokeBorder(Theme.ink.opacity(0.45), lineWidth: 1.2))
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
    }
}

/// A ball of scrunched-up notebook paper, in pencil: a lumpy outline, a few facets in shade,
/// and the creases between them.
private struct CrumpledBall: View {
    var body: some View {
        Canvas { context, size in
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }
            var outline = Path()
            outline.addLines([p(0.12, 0.32), p(0.3, 0.1), p(0.5, 0.15), p(0.7, 0.05), p(0.9, 0.27),
                              p(0.86, 0.48), p(0.97, 0.66), p(0.75, 0.92), p(0.52, 0.86),
                              p(0.3, 0.96), p(0.08, 0.76), p(0.15, 0.55)])
            outline.closeSubpath()
            context.fill(outline, with: .color(Color(red: 1, green: 0.976, blue: 0.93)))

            // Facets turned away from the light.
            var shade = Path()
            shade.addLines([p(0.5, 0.15), p(0.44, 0.45), p(0.7, 0.05)])
            shade.closeSubpath()
            shade.move(to: p(0.86, 0.48))
            shade.addLines([p(0.62, 0.6), p(0.97, 0.66)])
            shade.closeSubpath()
            shade.move(to: p(0.3, 0.96))
            shade.addLines([p(0.4, 0.68), p(0.52, 0.86)])
            shade.closeSubpath()
            shade.move(to: p(0.12, 0.32))
            shade.addLines([p(0.44, 0.45), p(0.15, 0.55)])
            shade.closeSubpath()
            context.fill(shade, with: .color(Color(red: 0.45, green: 0.36, blue: 0.3).opacity(0.28)))

            var creases = Path()
            creases.addLines([p(0.3, 0.1), p(0.44, 0.45), p(0.62, 0.6), p(0.75, 0.92)])
            creases.move(to: p(0.44, 0.45))
            creases.addLines([p(0.4, 0.68), p(0.08, 0.76)])
            creases.move(to: p(0.62, 0.6))
            creases.addLine(to: p(0.9, 0.27))
            creases.move(to: p(0.4, 0.68))
            creases.addLine(to: p(0.52, 0.86))
            context.stroke(creases, with: .color(.black.opacity(0.32)),
                           style: StrokeStyle(lineWidth: 0.8, lineCap: .round, lineJoin: .round))
            context.stroke(outline, with: .color(.black.opacity(0.7)),
                           style: StrokeStyle(lineWidth: 1, lineJoin: .round))
        }
        .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
    }
}
