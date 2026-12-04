import SwiftUI

/// The physical drawings follow the finger in either direction, including the 02a in-between.
/// Adjacent frames blend in an isolated canvas to avoid a stepped or washed-out dissolve.
struct SwipeTomato: View, Animatable {
    static let frameCount = 16
    var progress: CGFloat
    var fade: CGFloat
    var reduceMotion: Bool

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let p = min(1, max(0, progress))
        Canvas { context, size in
            // Reveal the intact fruit first, then scrub through the complete decay sequence.
            let last = Self.frameCount - 1
            let position = max(0, (p - 0.1) / 0.9) * CGFloat(last)
            let first = reduceMotion ? Int(position.rounded()) : Int(position)
            let second = min(last, first + 1)
            let blend = reduceMotion ? 0 : position - CGFloat(first)
            let edge = min(size.width, size.height)
            let bounds = CGRect(x: (size.width - edge) / 2, y: (size.height - edge) / 2,
                                width: edge, height: edge)
            // Additive premultiplied-alpha blending preserves the painted colors at overlaps.
            // The common square canvas keeps the stem, pulp and puddle registered.
            context.blendMode = .plusLighter
            context.opacity = 1 - blend
            context.draw(Image(decorative: String(format: "TomatoDecay%02d", first + 1)), in: bounds)
            if second != first && blend > 0 {
                context.opacity = blend
                context.draw(Image(decorative: String(format: "TomatoDecay%02d", second + 1)), in: bounds)
            }
        }
        .opacity(min(1, p / 0.1) * (1 - fade))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
