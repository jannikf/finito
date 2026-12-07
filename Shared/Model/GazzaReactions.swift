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

    /// On Today, Gazza stands behind the Up Next card, which hides his cropped lower edge.
    /// The overwhelmed drawing is whole: he flops over the card, wing and scarf hanging
    /// across its top edge, so it is drawn in front.
    var drapesOverCard: Bool { self == .overwhelmed }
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

    /// Said when the list was finished and someone reaches for more: the curtain is down,
    /// the bow is taken, and here comes another task.
    static let moreAfterTheBow = [
        String(localized: "More… what are you doing?"), String(localized: "More?! The curtain is DOWN."), String(localized: "Wait. You want MORE?"),
        String(localized: "I was taking off my makeup!"), String(localized: "After my bow? Che cosa?!"), String(localized: "The roses aren't even swept up."),
        String(localized: "You're not finished? I was.")
    ]

    /// What Gazza says when nothing has just happened, for the whole situation: how many
    /// tasks are open and done, the hour, whether the curtain already fell (what's open is
    /// an encore), and whether a new task is being typed this very moment.
    static func repertoire(open: Int, completed: Int, afterCurtain: Bool, drafting: Bool,
                           hour: Hour) -> (lines: [String], pose: GazzaPose) {
        switch (open, completed) {
        case (0, 0):
            switch hour {
            case .morning: ([String(localized: "Buongiorno! Nothing planned? Bold."), String(localized: "Well? I cleared my schedule."),
                             String(localized: "The stage is set. Where is the show?")], .sceptical)
            case .afternoon: ([String(localized: "Well? I cleared my schedule."), String(localized: "An empty stage. How avant-garde."),
                               String(localized: "I'm warmed up. Are you?")], .sceptical)
            case .evening: ([String(localized: "A quiet evening? Perfetto."), String(localized: "Nothing tonight? Che pace."),
                             String(localized: "The house lights are low, caro.")], .sceptical)
            case .lateNight: ([String(localized: "Go to bed, caro. I insist."), String(localized: "Even divas sleep, darling.")], .sceptical)
            }
        // Everything is done, and a new task is being typed: no more applause.
        case (0, _) where drafting:
            (moreAfterTheBow, .sceptical)
        case (0, _):
            ([String(localized: "Magnifico. I'll take the credit."), String(localized: "Finito! The house lights are up."),
              String(localized: "Take a bow. I already did."), String(localized: "Bravissimo. Roses by the door.")], .satisfied)
        case (1, 0):
            ([String(localized: "A solo! Very avant-garde."), String(localized: "Just one? Bellissimo."), String(localized: "One task. A monologue, si?")], .excited)
        case (1, _) where afterCurtain:
            ([String(localized: "Fine. One encore. ONE."), String(localized: "An encore, for the fans."), String(localized: "Back on stage? For you, si."),
              String(localized: "One more bow. Then I leave.")], .excited)
        case (1, _):
            ([String(localized: "The finale approaches!"), String(localized: "One more. Make it dramatic."), String(localized: "The last act, darling.")], .excited)
        case (2...5, _) where afterCurtain:
            ([String(localized: "This encore has encores."), String(localized: "So much for my curtain call."), String(localized: "The fans won't let me leave."),
              String(localized: "A second show? Nobody told me.")], .sceptical)
        case (2...5, _):
            ([String(localized: "One at a time, darling."), String(localized: "Andiamo! Piano, piano."), String(localized: "Allora… which one first?")], .confident)
        case (6...9, _):
            ([String(localized: "Piano, piano. Breathe."), String(localized: "A big show today, eh?"), String(localized: "Mamma mia, what a programme.")], .confident)
        default:
            ([String(localized: "Ten tasks?! Have mercy!"), String(localized: "Mamma mia, the programme!"), String(localized: "Fetch my fainting couch.")], .overwhelmed)
        }
    }

    /// A fixed pick for the situation, for places without a director to remember one.
    static func resting(open: Int, completed: Int, afterCurtain: Bool = false, drafting: Bool = false,
                        now: Date = Date(), calendar: Calendar = .current) -> Self {
        let (lines, pose) = repertoire(open: open, completed: completed, afterCurtain: afterCurtain,
                                       drafting: drafting, hour: Hour(now, calendar: calendar))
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
    /// The events the app reports are `added`, `completed`, `removed`, `undone`, `reordered`,
    /// `edited` and `drafting` (a new task's row opened). The director refines them into the
    /// scene that fits the situation.
    enum Event: CaseIterable {
        // Reported by the app.
        case added, completed, undone, reordered, removed, edited, drafting
        // Refinements of `added`.
        case firstTask, encore, encoreGrows, piling, crowded, lateShift
        // Refinements of `completed`.
        case firstWin, momentum, finale, cleared, grandFinale
        // Refinements of `removed`.
        case cancelledShow, cutToCurtain
        // A refinement of `drafting`: reaching for more after the list was finished.
        case moreAfterTheBow

        var pose: GazzaPose {
            switch self {
            case .firstTask, .edited, .drafting: .confident
            case .added, .undone, .removed, .lateShift, .encoreGrows, .moreAfterTheBow: .sceptical
            case .piling, .crowded: .overwhelmed
            case .completed, .momentum, .firstWin: .proud
            case .finale, .reordered, .encore: .excited
            case .cleared, .grandFinale, .cancelledShow: .dramatic
            case .cutToCurtain: .satisfied
            }
        }

        /// Big moments always get their line, even in the middle of quick typing or ticking.
        var isImportant: Bool {
            switch self {
            case .firstTask, .encore, .crowded, .finale, .cleared, .grandFinale, .undone, .cancelledShow,
                 .cutToCurtain, .moreAfterTheBow: true
            default: false
            }
        }

        var lines: [String] {
            switch self {
            case .firstTask: [
                String(localized: "Ecco! The curtain rises."), String(localized: "Andiamo! Act one."), String(localized: "Finalmente, a plot!"),
                String(localized: "Places, everyone! Presto!"), String(localized: "Ah, the overture. Bellissimo.")
            ]
            case .encore: [
                String(localized: "Mamma mia, an encore?!"), String(localized: "But I already took my bow!"), String(localized: "Again? Fine. For the fans."),
                String(localized: "The curtain was DOWN, darling."), String(localized: "Che sorpresa! A second act."), String(localized: "I had my coat on!"),
                String(localized: "More? What are you doing?!")
            ]
            case .encoreGrows: [
                String(localized: "Another? This encore has encores."), String(localized: "I'm calling my agent."), String(localized: "The fans are insatiable."),
                String(localized: "Still more? Bravo… I suppose."), String(localized: "The curtain is a suggestion now?")
            ]
            case .added: [
                String(localized: "Another one? Ma dai…"), String(localized: "Si, si. Add it to my tab."), String(localized: "The programme grows. Again."),
                String(localized: "More? I'm an artist, not a mule."), String(localized: "Bene. I'll pencil it in.")
            ]
            case .piling: [
                String(localized: "Basta! My schedule weeps."), String(localized: "This opera is getting long."), String(localized: "Mamma mia, the paperwork!"),
                String(localized: "Someone fetch my fan."), String(localized: "So many roles, so little me.")
            ]
            case .crowded: [
                String(localized: "Ten?! Madonna mia, mercy!"), String(localized: "Fetch my fainting couch!"), String(localized: "My agent will hear of this!"),
                String(localized: "An opera in far too many acts."), String(localized: "Che disastro! I need a nap.")
            ]
            case .lateShift: [
                String(localized: "At this hour? Mamma mia."), String(localized: "The theatre is closed, caro!"), String(localized: "Midnight rehearsals? Tragico.")
            ]
            case .firstWin: [
                String(localized: "Uno! The applause begins."), String(localized: "Bravo! A modest triumph."), String(localized: "The first bow. Molto elegante.")
            ]
            case .completed: [
                String(localized: "Bene! I'll allow it."), String(localized: "Another bow. Effortless."), String(localized: "Bravissimo. Mostly my doing."),
                String(localized: "Perfetto. Next!"), String(localized: "Ciao, little task!"), String(localized: "Arrivederci, task!")
            ]
            case .momentum: [
                String(localized: "Presto, presto! Look at us!"), String(localized: "Now THIS is tempo!"), String(localized: "A crescendo! Don't stop!"),
                String(localized: "Fantastico! Keep going!"), String(localized: "The crowd goes wild!")
            ]
            case .finale: [
                String(localized: "One left! The grand finale!"), String(localized: "Ecco, the last act!"), String(localized: "Save your best for the bow!"),
                String(localized: "I can hear the applause…")
            ]
            case .cleared: [
                String(localized: "FINITO! Bravissimo!"), String(localized: "Magnifico! I'll take the credit."), String(localized: "Throw the roses! Throw them!"),
                String(localized: "A standing ovation, per favore."), String(localized: "The critics weep with joy!")
            ]
            case .grandFinale: [
                String(localized: "A whole opera! I need a lie-down."), String(localized: "Stupendo! A legendary run!"), String(localized: "Verdi himself would weep.")
            ]
            case .undone: [
                String(localized: "Che cosa?! I'd taken my bow!"), String(localized: "An unrequested encore."), String(localized: "Back from the dead? Dramatic."),
                String(localized: "The curtain rises… again?")
            ]
            case .reordered: [
                String(localized: "A new leading role!"), String(localized: "Recasting! How scandalous."), String(localized: "As director, I approve."),
                String(localized: "Shuffle the cast, si.")
            ]
            case .removed: [
                String(localized: "Cut! We never speak of it."), String(localized: "Arrivederci. Nobody liked you."), String(localized: "A tighter show. Bellissimo."),
                String(localized: "Into the bin, con amore.")
            ]
            case .cutToCurtain: [
                String(localized: "Cut! And that's a wrap."), String(localized: "Finito… by editing. Clever."), String(localized: "A short show is still a show.")
            ]
            case .moreAfterTheBow: GazzaReaction.moreAfterTheBow
            case .drafting: []
            case .cancelledShow: [
                String(localized: "We cancel the whole show?!"), String(localized: "No show? Tragico… and restful."), String(localized: "Cancelled! The scandal!")
            ]
            case .edited: [
                String(localized: "A rewrite! Very professional."), String(localized: "Le mot giusto, finalmente."), String(localized: "Better diction. Bravo."),
                String(localized: "The libretto improves.")
            ]
            }
        }
    }

    private(set) var reaction: GazzaReaction?
    private(set) var revision = 0
    /// The list was finished (by ticking or cutting the last task, with something done today)
    /// and nothing has been ticked off since: what's open is an encore.
    private(set) var afterCurtain = false
    @ObservationIgnored private var recent: [String] = []
    /// The resting line is picked at random, then kept while the situation stays the same,
    /// so it doesn't change under the user's eyes on every redraw.
    @ObservationIgnored private var restingPick: (situation: String, line: String)?
    @ObservationIgnored private var lastReaction = Date.distantPast
    @ObservationIgnored private var lastHeard: [Event: Date] = [:]
    /// Ordinary moments are mostly met with silence: a line on every tick, add or shuffle
    /// soon wears thin. One is heard at most once a minute after any line, and the same
    /// kind of moment at most once a quarter of an hour. Big moments always get their line.
    static let ordinaryQuiet: TimeInterval = 60
    static let sceneRest: TimeInterval = 15 * 60
    @ObservationIgnored private var lastCompletion = Date.distantPast
    @ObservationIgnored var calendar = Calendar.current

    /// The quiet line for now, when no reaction is playing. `drafting`: a new task's row is
    /// open and being typed into.
    func resting(open: Int, completed: Int, drafting: Bool = false, now: Date = Date()) -> GazzaReaction {
        // Read, so a tap asking for another line (`anotherLine`) redraws whoever shows this one.
        _ = revision
        // Everything done with nothing open is the curtain, even straight after a launch.
        let curtain = afterCurtain || (open == 0 && completed > 0)
        let (lines, pose) = GazzaReaction.repertoire(open: open, completed: completed, afterCurtain: curtain,
                                                     drafting: drafting, hour: .init(now, calendar: calendar))
        let day = calendar.ordinality(of: .day, in: .era, for: now) ?? 0
        let situation = "\(day)|" + lines.joined(separator: "|")
        if let pick = restingPick, pick.situation == situation {
            return GazzaReaction(line: pick.line, pose: pose)
        }
        // A new situation: any of its lines, but not one Gazza has only just said.
        let line = lines.filter { $0 != restingPick?.line && $0 != recent.last }.randomElement() ?? lines[0]
        restingPick = (situation, line)
        return GazzaReaction(line: line, pose: pose)
    }

    /// The scene for an app event. `open` and `done` are the counts after it.
    func scene(for event: Event, open: Int, done: Int, now: Date) -> Event {
        switch event {
        case .added:
            if open >= 10 { return .crowded }
            if open == 1 { return done > 0 ? .encore : .firstTask }
            if afterCurtain { return .encoreGrows }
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
            if open == 0 { return done == 0 ? .cancelledShow : .cutToCurtain }
            return .removed
        case .drafting:
            return open == 0 && done > 0 ? .moreAfterTheBow : .drafting
        default:
            return event
        }
    }

    /// Gazza was tapped: whatever he was saying, he moves on to another of the lines for now.
    func anotherLine() {
        reaction = nil
        // Keeps the last line, so the new pick isn't the same one again.
        restingPick = (situation: "", line: restingPick?.line ?? "")
        revision += 1
    }

    func respond(to event: Event, open: Int, done: Int = 0, now: Date = Date()) {
        let scene = scene(for: event, open: open, done: done, now: now)
        switch event {
        case .completed:
            lastCompletion = now
            afterCurtain = open == 0
        case .removed where open == 0:
            afterCurtain = done > 0
        case .added where open == 1 && done > 0, .drafting where open == 0 && done > 0:
            // The list was empty with work done: whatever comes now is an encore.
            afterCurtain = true
        default:
            break
        }
        if open == 0 && done == 0 { afterCurtain = false }
        // Opening a row is only worth a line when it means more after the bow.
        guard !scene.lines.isEmpty else { return }
        // Fast entry and completion stay fast. A reaction never interrupts typing or taps.
        if !scene.isImportant {
            guard now.timeIntervalSince(lastReaction) >= Self.ordinaryQuiet,
                  now.timeIntervalSince(lastHeard[scene] ?? .distantPast) >= Self.sceneRest else { return }
        }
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
        lastReaction = now
        lastHeard[scene] = now
    }

    func settle() { reaction = nil }
}
