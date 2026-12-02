import SwiftUI

/// A finished task's tile on its way from its row to the tray icon, in global coordinates.
struct TileFlight: Identifiable {
    let id: UUID
    let title: String
    let from: CGRect
    let to: CGRect

    func offsetBy(dx: CGFloat, dy: CGFloat) -> TileFlight {
        TileFlight(id: id, title: title, from: from.offsetBy(dx: dx, dy: dy), to: to.offsetBy(dx: dx, dy: dy))
    }
}

/// A finished task on its way to the tray: the struck-through slip folds into a Limone tile
/// and arcs down into its place, turning a little as it goes.
struct FlyingTileView: View {
    let flight: TileFlight
    var onLanded: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        Color.clear
            .modifier(TileArc(progress: progress, flight: flight))
            .onAppear {
                withAnimation(.timingCurve(0.45, 0, 0.25, 1, duration: 0.55)) {
                    progress = 1
                } completion: {
                    onLanded()
                }
            }
            .accessibilityHidden(true)
    }
}

/// Draws the tile at `progress` along its flight: a curve that lifts off the row before
/// dropping into the tray, shrinking from the row's size to the tile's.
private struct TileArc: ViewModifier, Animatable {
    var progress: CGFloat
    let flight: TileFlight

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let t = progress
        let a = CGPoint(x: flight.from.midX, y: flight.from.midY)
        let b = CGPoint(x: flight.to.midX, y: flight.to.midY)
        // The control point sits above the higher end, so the tile rises before it falls.
        let c = CGPoint(x: a.x + (b.x - a.x) * 0.35, y: min(a.y, b.y) - 70)
        let u = 1 - t
        let x = u * u * a.x + 2 * u * t * c.x + t * t * b.x
        let y = u * u * a.y + 2 * u * t * c.y + t * t * b.y
        // The slip folds into a tile over the first third of the flight.
        let fold = min(1, t / 0.35)
        let w = flight.from.width + (flight.to.width - flight.from.width) * fold
        let h = flight.from.height + (flight.to.height - flight.from.height) * fold

        return ZStack {
            SketchShape(radius: 8)
                .fill(Theme.slip)
                .overlay { PencilStroke(shape: SketchShape(radius: 8), opacity: 0.5) }
                .overlay {
                    Text(flight.title)
                        .font(Theme.text(15, .medium))
                        .strikethrough()
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                }
                .opacity(1 - fold)
            ZStack {
                Pigment(shape: SketchShape(radius: 3, wobble: 0.4), color: Theme.butter)
                PencilStroke(shape: SketchShape(radius: 3, wobble: 0.4), opacity: 0.9, width: 1)
            }
            .opacity(fold)
        }
        .frame(width: max(1, w), height: max(1, h))
        .clipped()
        .rotationEffect(.degrees(Double(sin(t * .pi)) * -14))
        .shadow(color: Theme.ink.opacity(0.18 * Double(sin(t * .pi))), radius: 6, y: 4)
        .position(x: x, y: y)
    }
}
