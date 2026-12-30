import SwiftUI

struct NotebookTape: View {
    /// What the card holds. When it changes to something new, the tape is pressed on again,
    /// unrolling from the left; nil keeps it still.
    var roll: AnyHashable? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var laid: CGFloat = 1

    private let length: CGFloat = 48

    var body: some View {
        Pigment(shape: SketchShape(radius: 1, wobble: 1.2), color: Theme.pomodoro.opacity(0.82))
            .frame(width: length, height: 17)
            // Unrolled so far from the left; the roll itself rides at the end, lifted a touch.
            .mask(alignment: .leading) { Rectangle().frame(width: length * laid) }
            .offset(y: (1 - laid) * -1.5)
            .rotationEffect(.degrees(-7))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { consider(roll) }
            .onChange(of: roll) { _, key in consider(key) }
    }

    private func consider(_ key: AnyHashable?) {
        guard !reduceMotion, let elapsed = TapeRoll.rollElapsed(for: key) else { return }
        // The same card can be built more than once as it appears; each copy picks the roll
        // up where it has got to, so a later copy doesn't show the tape already on.
        let wait = TapeRoll.delay - elapsed
        if wait > 0 {
            laid = 0
            withAnimation(.timingCurve(0.3, 0.6, 0.35, 1, duration: TapeRoll.duration).delay(wait)) { laid = 1 }
        } else {
            let done = min(1, -wait / TapeRoll.duration)
            laid = done
            withAnimation(.easeOut(duration: TapeRoll.duration * (1 - done))) { laid = 1 }
        }
    }
}

/// Which card the tape was last pressed onto, shared by every card so a row coming back
/// into view, or a card redrawn, doesn't roll it again.
@MainActor
enum TapeRoll {
    /// The empty card the first task is typed onto.
    static let draft: AnyHashable = "draft"

    /// Waits for the card before to fade out, so its tape doesn't hide the new one going on.
    static let delay: TimeInterval = 0.35
    static let duration: TimeInterval = 0.8

    private static var last: AnyHashable?
    /// When the tape began going onto `last`; nil when it went on without a roll.
    private static var rollStarted: Date?

    /// The next card to appear is new, not one that was there already: its tape rolls on
    /// even if it is the first card since the app opened (the first task, typed on the Mac).
    static func rollNext() {
        last = fresh
        rollStarted = nil
    }

    private static let fresh: AnyHashable = "fresh"

    /// How far into its roll the tape on this card is, or nil if it should simply be on.
    static func rollElapsed(for key: AnyHashable?) -> TimeInterval? {
        guard let key else { return nil }
        if key == last {
            guard let rollStarted else { return nil }
            let elapsed = Date().timeIntervalSince(rollStarted)
            return elapsed < delay + duration ? elapsed : nil
        }
        let previous = last
        last = key
        // The first task typed on the draft card becomes the card's task: same tape, still
        // going on if it hadn't finished.
        if previous == draft { return rollElapsed(for: key) }
        rollStarted = nil
        // The first card since the app opened was already there, tape on, unless it is the
        // empty card + just brought out.
        if previous == nil && key != draft { return nil }
        rollStarted = Date()
        return 0
    }
}

private struct NotebookCard: ViewModifier {
    var tilted: Bool
    var shown: Bool
    var taped: Bool
    var tapeRoll: AnyHashable?

    func body(content: Content) -> some View {
        // Only the paper tilts. Text, hit targets, and measured drag slots stay level.
        // Hidden, it leaves the content as it is, so a view can go on and off the card
        // without being rebuilt.
        content.background {
            if shown {
                SketchShape(radius: 13)
                    .fill(Theme.slip)
                    .overlay { PencilStroke(shape: SketchShape(radius: 13), opacity: 0.72, width: 0.9) }
                    .rotationEffect(.degrees(tilted ? 1 : 0))
                    .shadow(color: Theme.shadow.opacity(0.09), radius: 5, y: 3)
            }
        }
        .overlay(alignment: .topLeading) {
            if shown && taped { NotebookTape(roll: tapeRoll).offset(x: 27, y: -8) }
        }
    }
}

extension View {
    /// `tapeRoll`: what the card holds, for the tape to be pressed on again when it changes.
    /// `taped`: the red tape that marks Up Next; off for a card that isn't it.
    func notebookCard(tilted: Bool = true, shown: Bool = true, taped: Bool = true, tapeRoll: AnyHashable? = nil) -> some View {
        modifier(NotebookCard(tilted: tilted, shown: shown, taped: taped, tapeRoll: tapeRoll))
    }
}

// MARK: Swapping the empty state and the list
