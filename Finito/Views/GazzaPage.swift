import SwiftUI

/// The left page of the Duo opened up: what's done today, across the fold from what's still
/// to do. A tick on the right lands here; a tap on a finished check sends it back. Gazza
/// stands at the foot of the page, the same Gazza who otherwise perches on Up Next, so he
/// moves here rather than appearing twice.
struct GazzaPage: View {
    enum Scene { case tasks, empty, cleared }

    let reaction: GazzaReaction
    let scene: Scene
    /// The page's side margin, as the list's on the right page.
    let inset: CGFloat
    /// A task carried from the right page is over this one: let go, it's finished.
    var isDropTarget = false
    /// Where the finished rows are, and the one being carried back across.
    var doneFrames: FrameBook? = nil
    var carriedID: UUID? = nil
    /// Gazza tapped: he says something else.
    var onTapGazza: () -> Void = {}
    @Environment(FinitoStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true

    // With a page of his own, Gazza moves: a bow as the list is cleared, a hop as a task lands
    // on his page, a lean toward the fold while one is carried over it, a wiggle when tapped.
    @State private var tilt: Double = 0
    @State private var lift: CGFloat = 0
    @State private var performing: Task<Void, Never>?

    private var asset: String {
        switch scene {
        case .tasks: GazzaTaskArtwork(pose: reaction.pose).rawValue
        case .empty: "GazzaEmptyTrousers"
        case .cleared: "GazzaCleared"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // Where "Today" sits on the right page, so the two titles face each other.
                    NotebookTitle(title: store.filedToday.isEmpty ? String(localized: "Done today")
                                  : String(localized: "Done today · \(store.filedToday.count)"), size: SketchNavHeader.titleSize)
                        .padding(.top, 16 + SketchNavHeader.titleDrop)
                        .padding(.bottom, 14)
                    DoneTodayList(frames: doneFrames, carriedID: carriedID)
                }
                .padding(.horizontal, inset)
                .padding(.bottom, 20)
                .animation(.snappy(duration: 0.3), value: store.filedToday.map(\.id))
            }
            .scrollIndicators(.hidden)
            gazza
        }
        .background {
            if isDropTarget {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Theme.highlight.opacity(0.7))
                    .padding(10)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: isDropTarget)
    }

    /// Gazza at the foot of the page with his line beside him.
    private var gazza: some View {
        HStack(alignment: .bottom, spacing: 0) {
            GazzaSpeech(text: reaction.line, size: 26,
                        pointer: SpeechPointer(at: 0.75, to: CGSize(width: 22, height: 26), bow: 7))
                .frame(width: 170)
                .padding(.bottom, 92)
                .swapVeiled()
            ReferenceGazza(asset: asset)
                .frame(height: 170)
                .rotationEffect(.degrees(tilt + (isDropTarget && !reduceMotion ? 6 : 0)), anchor: .bottom)
                .offset(y: lift)
                .animation(.spring(duration: 0.35, bounce: 0.35), value: isDropTarget)
                .swapVeiled()
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 10)
        .animation(.easeInOut(duration: 0.3), value: asset)
        .contentShape(Rectangle())
        .onTapGesture {
            if hapticsOn { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            onTapGazza()
            perform(Self.wiggle)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Gazza: \(reaction.line)"))
        .accessibilityHint(Text("Says something else"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onTapGazza() }
        .onChange(of: scene) { old, new in
            // The last task is in: a curtain call, once the cleared pose is on.
            if new == .cleared && old != .cleared { perform(Self.bow, after: 0.4) }
        }
        .onChange(of: store.filedToday.count) { old, new in
            if new > old && scene != .cleared { perform(Self.hop) }
        }
    }

    // MARK: Moves

    /// A move: tilt (degrees, toward the fold) and lift (points, up is negative), each held for
    /// its time in seconds.
    private struct Beat {
        var tilt: Double
        var lift: CGFloat
        var seconds: Double
    }

    /// Two deep dips toward the fold, the second a little shallower.
    private static let bow: [Beat] = [
        Beat(tilt: 16, lift: 4, seconds: 0.45), Beat(tilt: 0, lift: 0, seconds: 0.4),
        Beat(tilt: 12, lift: 3, seconds: 0.4), Beat(tilt: 0, lift: 0, seconds: 0.4),
    ]
    private static let hop: [Beat] = [Beat(tilt: -2, lift: -16, seconds: 0.16), Beat(tilt: 0, lift: 0, seconds: 0.3)]
    private static let wiggle: [Beat] = [
        Beat(tilt: -5, lift: 0, seconds: 0.1), Beat(tilt: 5, lift: 0, seconds: 0.12),
        Beat(tilt: -3, lift: 0, seconds: 0.1), Beat(tilt: 0, lift: 0, seconds: 0.12),
    ]

    /// Plays a move, cutting short any still playing. None with Reduce Motion.
    private func perform(_ beats: [Beat], after delay: Double = 0) {
        guard !reduceMotion else { return }
        performing?.cancel()
        performing = Task { @MainActor in
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            for beat in beats {
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: beat.seconds)) {
                    tilt = beat.tilt
                    lift = beat.lift
                }
                try? await Task.sleep(for: .seconds(beat.seconds))
            }
        }
    }
}
