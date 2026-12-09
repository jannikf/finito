import SwiftUI

/// Every pose above Up Next uses a complete drawing. The card hides the lower half;
/// sliding it away can reveal the same bird rather than a flat, cropped edge.
enum GazzaTaskArtwork: String, CaseIterable {
    case folded = "GazzaRevealConfident"
    case encore = "GazzaRevealEncore"
    case overwhelmed = "GazzaRevealOverwhelmed"

    init(pose: GazzaPose) {
        switch pose {
        case .confident, .proud, .sceptical, .satisfied: self = .folded
        case .excited, .dramatic: self = .encore
        case .overwhelmed: self = .overwhelmed
        }
    }

    var size: CGSize {
        switch self {
        case .folded: CGSize(width: 1086, height: 1448)
        case .encore: CGSize(width: 1123, height: 1401)
        case .overwhelmed: CGSize(width: 1105, height: 1423)
        }
    }

    /// The feet fit behind even a one-line Up Next card.
    var height: CGFloat {
        switch self {
        case .folded: 228
        case .encore: 224
        case .overwhelmed: 286
        }
    }
}

struct GazzaTaskPortrait: View {
    let pose: GazzaPose
    var lowerBody = false
    /// How far Gazza stands raised above his frame (negative: lowered). The upper half
    /// reaches down this far to meet the card, and the lower half starts this much further
    /// into the picture.
    var lift: CGFloat = 0

    static let portraitHeight: CGFloat = 125
    static let cardOverlap: CGFloat = 6
    /// Today on iPhone, where he perches on the Up Next card.
    static let cardLift: CGFloat = 12

    var body: some View {
        let artwork = GazzaTaskArtwork(pose: pose)
        GeometryReader { geometry in
            // A costume must be drawn to the same size and pose as the picture it dresses.
            Image(decorative: GazzaWardrobe.asset(artwork.rawValue))
                .resizable()
                .frame(width: artwork.height * artwork.size.width / artwork.size.height,
                       height: artwork.height)
                .mask(alignment: .top) {
                    Rectangle()
                        .frame(height: geometry.size.height + (lowerBody ? 0 : lift))
                        .offset(y: lowerBody ? split : 0)
                }
                .position(x: geometry.size.width / 2,
                          y: artwork.height / 2 - (lowerBody ? split : 0))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Where the picture is cut between the half above the card and the half behind it.
    private var split: CGFloat { Self.portraitHeight + lift - Self.cardOverlap }
}
