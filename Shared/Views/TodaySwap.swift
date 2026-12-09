import SwiftUI

/// How far the content around "Today" is shown while the empty state and the list swap:
/// 1 at rest. The title itself is drawn in the same place by both, so it never fades.
private struct SwapVeilKey: EnvironmentKey {
    static let defaultValue: Double = 1
}

extension EnvironmentValues {
    var swapVeil: Double {
        get { self[SwapVeilKey.self] }
        set { self[SwapVeilKey.self] = newValue }
    }
}

/// Hands the swap's progress to the views inside as `swapVeil`, so each fades only what
/// surrounds the title. Animatable, so the value steps through every frame: an environment
/// value set straight from a transition phase would jump.
private struct SwapVeil: ViewModifier, Animatable {
    var veil: Double

    nonisolated var animatableData: Double {
        get { veil }
        set { veil = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.swapVeil, veil)
    }
}

/// The outgoing content goes first and the incoming content follows once it has gone,
/// so the two never show over each other, while "Today" holds still throughout.
@MainActor
enum TodaySwap {
    static let out: Double = 0.14
    private static let veil = AnyTransition.modifier(active: SwapVeil(veil: 0), identity: SwapVeil(veil: 1))
    /// The outgoing view fades as a whole: a view being removed no longer updates inside,
    /// so it can't fade by parts. Its "Today" sits on the incoming one's, which is solid
    /// from the start, so the title still doesn't flicker.
    static let swap = AnyTransition.asymmetric(
        insertion: veil.animation(.easeOut(duration: 0.24).delay(out)),
        removal: .opacity.animation(.easeIn(duration: out)))
}

private struct SwapVeiled: ViewModifier {
    @Environment(\.swapVeil) private var veil

    func body(content: Content) -> some View {
        content.opacity(veil)
    }
}

extension View {
    /// Fades with the swap between the empty state and the list.
    func swapVeiled() -> some View { modifier(SwapVeiled()) }
}
