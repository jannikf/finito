import Foundation
import Observation

enum GazzaPose: String, Sendable {
    case confident = "GazzaConfident"
    case excited = "GazzaExcited"
    case sceptical = "GazzaSceptical"
    case proud = "GazzaProud"
    case dramatic = "GazzaDramatic"
    case satisfied = "GazzaSatisfied"
    case overwhelmed = "GazzaOverwhelmed"
}

/// Gazza is a drama queen with an Italian stage behind him: every line is a performance.
/// What he says depends on the whole situation, not just the last tap: how many tasks are
/// open and done today, whether the curtain already fell once, the hour, and the pace.
struct GazzaReaction: Equatable, Sendable {
    let line: String
    let pose: GazzaPose

    enum Hour: Sendable {
        case morning, afternoon, evening, lateNight

        init(_ date: Date, calendar: Calendar = .current) {
            switch calendar.component(.hour, from: date) {
            case 5..<12: self = .morning
            case 12..<18: self = .afternoon
            case 18..<23: self = .evening
            default: self = .lateNight
            }
        }
    }

    /// What Gazza says when nothing has just happened. The same situation keeps the same
    /// line for the day, so it doesn't change under the user's eyes on every redraw.
    /// `afterCurtain`: the list was cleared earlier, and what is open now is an encore.
    static func resting(open: Int, completed: Int, afterCurtain: Bool = false,
                        now: Date = Date(), calendar: Calendar = .current) -> Self {
        let hour = Hour(now, calendar: calendar)
        let (lines, pose): ([String], GazzaPose) = switch (open, completed) {
        case (0, 0):
            switch hour {
            case .morning: (["Buongiorno! Nothing planned? Bold.", "Well? I cleared my schedule.",
                             "The stage is set. Where is the show?"], .sceptical)
            case .afternoon: (["Well? I cleared my schedule.", "An empty stage. How avant-garde.",
                               "I'm warmed up. Are you?"], .sceptical)
            case .evening: (["A quiet evening? Perfetto.", "Nothing tonight? Che pace.",
                             "The house lights are low, caro."], .sceptical)
            case .lateNight: (["Go to bed, caro. I insist.", "Even divas sleep, darling."], .sceptical)
            }
        case (0, _):
            (["Magnifico. I'll take the credit.", "Finito! The house lights are up.",
              "Take a bow. I already did.", "Bravissimo. Roses by the door."], .satisfied)
        case (1, 0):
            (["A solo! Very avant-garde.", "Just one? Bellissimo.", "One task. A monologue, si?"], .excited)
        case (1, _) where afterCurtain:
            (["Fine. One encore. ONE.", "An encore, for the fans.", "Back on stage? For you, si."], .excited)
        case (1, _):
            (["The finale approaches!", "One more. Make it dramatic.", "The last act, darling."], .excited)
        case (2...5, _):
            (["One at a time, darling.", "Andiamo! Piano, piano.", "Allora… which one first?"], .confident)
        case (6...9, _):
            (["Piano, piano. Breathe.", "A big show today, eh?", "Mamma mia, what a programme."], .confident)
        default:
            (["Ten tasks?! Have mercy!", "Mamma mia, the programme!", "Fetch my fainting couch."], .overwhelmed)
        }
        let day = calendar.ordinality(of: .day, in: .era, for: now) ?? 0
        let pick = abs(open &* 31 &+ completed &* 7 &+ day) % lines.count
        return Self(line: lines[pick], pose: pose)
    }
}

/// Local UI events only. No task title is accepted, inspected, stored, or quoted.
/// Sync, launches, panel reveals and history browsing never start a fresh performance.
@MainActor
@Observable
final class GazzaDirector {
    /// The events the app reports are `added`, `completed`, `removed`, `undone`, `reordered`
    /// and `edited`. The director refines them into the scene that fits the situation.
    enum Event: CaseIterable {
        // Reported by the app.
        case added, completed, undone, reordered, removed, edited
        // Refinements of `added`.
        case firstTask, encore, piling, crowded, lateShift
        // Refinements of `completed`.
        case firstWin, momentum, finale, cleared, grandFinale
        // A refinement of `removed`.
        case cancelledShow

        var pose: GazzaPose {
            switch self {
            case .firstTask, .edited: .confident
            case .added, .undone, .removed, .lateShift: .sceptical
            case .piling, .crowded: .overwhelmed
            case .completed, .momentum, .firstWin: .proud
            case .finale, .reordered, .encore: .excited
            case .cleared, .grandFinale, .cancelledShow: .dramatic
            }
        }

        /// Big moments always get their line, even in the middle of quick typing or ticking.
        var isImportant: Bool {
            switch self {
            case .firstTask, .encore, .crowded, .finale, .cleared, .grandFinale, .undone, .cancelledShow: true
            default: false
            }
        }

        var lines: [String] {
            switch self {
            case .firstTask: [
                "Ecco! The curtain rises.", "Andiamo! Act one.", "Finalmente, a plot!",
                "Places, everyone! Presto!", "Ah, the overture. Bellissimo."
            ]
            case .encore: [
                "Mamma mia, an encore?!", "But I already took my bow!", "Again? Fine. For the fans.",
                "The curtain was DOWN, darling.", "Che sorpresa! A second act."
            ]
            case .added: [
                "Another one? Ma dai…", "Si, si. Add it to my tab.", "The programme grows. Again.",
                "More? I'm an artist, not a mule.", "Bene. I'll pencil it in."
            ]
            case .piling: [
                "Basta! My schedule weeps.", "This opera is getting long.", "Mamma mia, the paperwork!",
                "Someone fetch my fan.", "So many roles, so little me."
            ]
            case .crowded: [
                "Ten?! Madonna mia, mercy!", "Fetch my fainting couch!", "My agent will hear of this!",
                "An opera in far too many acts.", "Che disastro! I need a nap."
            ]
            case .lateShift: [
                "At this hour? Mamma mia.", "The theatre is closed, caro!", "Midnight rehearsals? Tragico."
            ]
            case .firstWin: [
                "Uno! The applause begins.", "Bravo! A modest triumph.", "The first bow. Molto elegante."
            ]
            case .completed: [
                "Bene! I'll allow it.", "Another bow. Effortless.", "Bravissimo. Mostly my doing.",
                "Perfetto. Next!", "Ciao, little task!", "Arrivederci, task!"
            ]
            case .momentum: [
                "Presto, presto! Look at us!", "Now THIS is tempo!", "A crescendo! Don't stop!",
                "Fantastico! Keep going!", "The crowd goes wild!"
            ]
            case .finale: [
                "One left! The grand finale!", "Ecco, the last act!", "Save your best for the bow!",
                "I can hear the applause…"
            ]
            case .cleared: [
                "FINITO! Bravissimo!", "Magnifico! I'll take the credit.", "Throw the roses! Throw them!",
                "A standing ovation, per favore.", "The critics weep with joy!"
            ]
            case .grandFinale: [
                "A whole opera! I need a lie-down.", "Stupendo! A legendary run!", "Verdi himself would weep."
            ]
            case .undone: [
                "Che cosa?! I'd taken my bow!", "An unrequested encore.", "Back from the dead? Dramatic.",
                "The curtain rises… again?"
            ]
            case .reordered: [
                "A new leading role!", "Recasting! How scandalous.", "As director, I approve.",
                "Shuffle the cast, si."
            ]
            case .removed: [
                "Cut! We never speak of it.", "Arrivederci. Nobody liked you.", "A tighter show. Bellissimo.",
                "Into the bin, con amore."
            ]
            case .cancelledShow: [
                "We cancel the whole show?!", "No show? Tragico… and restful.", "Cancelled! The scandal!"
            ]
            case .edited: [
                "A rewrite! Very professional.", "Le mot giusto, finalmente.", "Better diction. Bravo.",
                "The libretto improves."
            ]
            }
        }
    }

    private(set) var reaction: GazzaReaction?
    private(set) var revision = 0
    /// The list was cleared and nothing has been ticked off since: what's open is an encore.
    private(set) var afterCurtain = false
    @ObservationIgnored private var recent: [String] = []
    @ObservationIgnored private var lastOrdinaryReaction = Date.distantPast
    @ObservationIgnored private var lastCompletion = Date.distantPast
    @ObservationIgnored var calendar = Calendar.current

    /// The quiet line for now, when no reaction is playing.
    func resting(open: Int, completed: Int, now: Date = Date()) -> GazzaReaction {
        .resting(open: open, completed: completed, afterCurtain: afterCurtain, now: now, calendar: calendar)
    }

    /// The scene for an app event. `open` and `done` are the counts after it.
    func scene(for event: Event, open: Int, done: Int, now: Date) -> Event {
        switch event {
        case .added:
            if open >= 10 { return .crowded }
            if open == 1 { return done > 0 ? .encore : .firstTask }
            if GazzaReaction.Hour(now, calendar: calendar) == .lateNight { return .lateShift }
            if open >= 6 { return .piling }
            return .added
        case .completed:
            if open == 0 { return done >= 8 ? .grandFinale : .cleared }
            if open == 1 { return .finale }
            if now.timeIntervalSince(lastCompletion) < 15 { return .momentum }
            if done == 1 { return .firstWin }
            return .completed
        case .removed:
            return open == 0 && done == 0 ? .cancelledShow : .removed
        default:
            return event
        }
    }

    func respond(to event: Event, open: Int, done: Int = 0, now: Date = Date()) {
        let scene = scene(for: event, open: open, done: done, now: now)
        if event == .completed {
            lastCompletion = now
            afterCurtain = open == 0
        }
        if open == 0 && done == 0 { afterCurtain = false }
        // Fast entry and completion stay fast. A reaction never interrupts typing or taps.
        guard scene.isImportant || now.timeIntervalSince(lastOrdinaryReaction) >= 3 else { return }
        let choices = scene.lines.filter { !recent.contains($0) }
        // Once a small category is exhausted, reuse its least-recently heard line.
        // Random fallback could otherwise repeat the very last line.
        let line = choices.randomElement() ?? scene.lines.min {
            (recent.lastIndex(of: $0) ?? -1) < (recent.lastIndex(of: $1) ?? -1)
        } ?? scene.lines[0]
        recent.append(line)
        if recent.count > 16 { recent.removeFirst() }
        reaction = GazzaReaction(line: line, pose: scene.pose)
        revision += 1
        lastOrdinaryReaction = now
    }

    func settle() { reaction = nil }
}
