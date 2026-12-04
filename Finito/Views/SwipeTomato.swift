import SwiftUI

/// A whole tomato grows with the finger. Deleting crossfades to a separate illustration
/// of torn skin, seeds and pulp, which remains visible for a beat before it clears.
struct SwipeTomato: View {
    var progress: CGFloat
    var mush: CGFloat
    var fade: CGFloat
    var reduceMotion: Bool

    var body: some View {
        let growth = reduceMotion ? 1 : 0.45 + 0.55 * min(1, max(0, progress))
        ZStack {
            Image(decorative: "TomatoWhole")
                .resizable()
                .scaledToFit()
                .opacity(1 - mush)
            Image(decorative: "TomatoMush")
                .resizable()
                .scaledToFit()
                .opacity(mush)
        }
        .scaleEffect(growth)
        .opacity(min(1, max(0, progress) / 0.12) * (1 - fade))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
