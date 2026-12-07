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
        "More… what are you doing?", "More?! The curtain is DOWN.", "Wait. You want MORE?",
        "I was taking off my makeup!", "After my bow? Che cosa?!", "The roses aren't even swept up.",
        "You're not finished? I was."
    ]

    /// What Gazza says when nothing has just happened, for the whole situation: how many
    /// tasks are open and done, the hour, whether the curtain already fell (what's open is
    /// an encore), and whether a new task is being typed this very moment.
    static func repertoire(open: Int, completed: Int, afterCurtain: Bool, drafting: Bool,
                           hour: Hour) -> (lines: [String], pose: GazzaPose) {
        switch (open, completed) {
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
        // Everything is done, and a new task is being typed: no more applause.
        case (0, _) where drafting:
            (moreAfterTheBow, .sceptical)
        case (0, _):
            (["Magnifico. I'll take the credit.", "Finito! The house lights are up.",
              "Take a bow. I already did.", "Bravissimo. Roses by the door."], .satisfied)
        case (1, 0):
            (["A solo! Very avant-garde.", "Just one? Bellissimo.", "One task. A monologue, si?"], .excited)
        case (1, _) where afterCurtain:
            (["Fine. One encore. ONE.", "An encore, for the fans.", "Back on stage? For you, si.",
              "One more bow. Then I leave."], .excited)
        case (1, _):
            (["The finale approaches!", "One more. Make it dramatic.", "The last act, darling."], .excited)
        case (2...5, _) where afterCurtain:
            (["This encore has encores.", "So much for my curtain call.", "The fans won't let me leave.",
              "A second show? Nobody told me."], .sceptical)
        case (2...5, _):
            (["One at a time, darling.", "Andiamo! Piano, piano.", "Allora… which one first?"], .confident)
        case (6...9, _):
            (["Piano, piano. Breathe.", "A big show today, eh?", "Mamma mia, what a programme."], .confident)
        default:
            (["Ten tasks?! Have mercy!", "Mamma mia, the programme!", "Fetch my fainting couch."], .overwhelmed)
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
                "Ecco! The curtain rises.", "Andiamo! Act one.", "Finalmente, a plot!",
                "Places, everyone! Presto!", "Ah, the overture. Bellissimo."
            ]
            case .encore: [
                "Mamma mia, an encore?!", "But I already took my bow!", "Again? Fine. For the fans.",
                "The curtain was DOWN, darling.", "Che sorpresa! A second act.", "I had my coat on!",
                "More? What are you doing?!"
            ]
            case .encoreGrows: [
                "Another? This encore has encores.", "I'm calling my agent.", "The fans are insatiable.",
                "Still more? Bravo… I suppose.", "The curtain is a suggestion now?"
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
            case .cutToCurtain: [
                "Cut! And that's a wrap.", "Finito… by editing. Clever.", "A short show is still a show."
            ]
            case .moreAfterTheBow: GazzaReaction.moreAfterTheBow
            case .drafting: []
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
