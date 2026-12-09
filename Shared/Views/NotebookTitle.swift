import SwiftUI

/// The few red marks that make Finito a notebook: an underline and a piece of tape.
/// Decorations never take input or participate in accessibility.
struct NotebookUnderline: View {
    var width: CGFloat = 110

    var body: some View {
        TodayBrushUnderline(width: width)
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

struct NotebookTitle: View {
    let title: String
    var size: CGFloat = 34
    var weight: Font.Weight = .bold
    var brush = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Page titles are a word or two: at the largest text sizes they shrink to fit
            // the line rather than break in the middle of a word.
            Text(title)
                .font(Theme.text(size, weight))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .accessibilityAddTraits(.isHeader)
            if brush {
                TodayBrushUnderline(width: size * 2.85)
            } else {
                NotebookUnderline(width: min(130, CGFloat(title.count) * 17))
            }
        }
    }
}
