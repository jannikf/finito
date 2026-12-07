import SwiftUI

/// Reference-derived illustrations keep the approved pose and silhouette intact.
struct ReferenceGazza: View {
    let asset: String

    var body: some View {
        // In costume for the season, where there's a picture of it.
        Image(decorative: GazzaWardrobe.asset(asset))
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
