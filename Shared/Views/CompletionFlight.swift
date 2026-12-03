import SwiftUI

/// A finished task's check on its way to the Completed icon, in global coordinates.
struct CompletionFlight: Identifiable {
    let id: UUID
    let title: String
    let from: CGRect
    let to: CGRect

    func offsetBy(dx: CGFloat, dy: CGFloat) -> CompletionFlight {
        CompletionFlight(id: id, title: title, from: from.offsetBy(dx: dx, dy: dy), to: to.offsetBy(dx: dx, dy: dy))
    }
}

/// A small red check arcs to Completed after the task's tick and strike-through.
struct FlyingCheckView: View {
    let flight: CompletionFlight
    var onLanded: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        Color.clear
            .modifier(CheckArc(progress: progress, flight: flight))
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
/// settling at the Completed icon.
private struct CheckArc: ViewModifier, Animatable {
    var progress: CGFloat
    let flight: CompletionFlight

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
        let size = 22 - 8 * t
        return SketchGlyph(kind: .check, size: size, color: Theme.accent)
            .opacity(1 - 0.35 * t)
            .position(x: x, y: y)
    }
}
