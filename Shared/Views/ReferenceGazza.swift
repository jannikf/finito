import SwiftUI

/// Reference-derived illustrations keep the approved pose and silhouette intact.
struct ReferenceGazza: View {
    let asset: String

    var body: some View {
        Image(decorative: asset)
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
