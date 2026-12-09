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
    static let moreAfterTheBow = GazzaLines.moreAfterTheBow

    /// What Gazza says when nothing has just happened, for the whole situation: how many
    /// tasks are open and done, the hour, whether the curtain already fell (what's open is
    /// an encore), and whether a new task is being typed this very moment. `scene` names the
    /// lines, so `GazzaMemory` can remember which of them were heard.
    static func repertoire(open: Int, completed: Int, afterCurtain: Bool, drafting: Bool,
                           hour: Hour) -> (lines: [String], pose: GazzaPose, scene: String) {
        switch (open, completed) {
        case (0, 0):
            switch hour {
            case .morning: (GazzaLines.emptyMorning, .sceptical, "emptyMorning")
            case .afternoon: (GazzaLines.emptyAfternoon, .sceptical, "emptyAfternoon")
            case .evening: (GazzaLines.emptyEvening, .sceptical, "emptyEvening")
            case .lateNight: (GazzaLines.emptyLateNight, .sceptical, "emptyLateNight")
            }
        // Everything is done, and a new task is being typed: no more applause.
        case (0, _) where drafting:
            (GazzaLines.moreAfterTheBow, .sceptical, "moreAfterTheBow")
        case (0, _):
            (GazzaLines.allDone, .satisfied, "allDone")
        case (1, 0):
            (GazzaLines.solo, .excited, "solo")
        case (1, _) where afterCurtain:
            (GazzaLines.soloEncore, .excited, "soloEncore")
        case (1, _):
            (GazzaLines.lastOne, .excited, "lastOne")
        case (2...5, _) where afterCurtain:
            (GazzaLines.encoreShow, .sceptical, "encoreShow")
        case (2...5, _):
            (GazzaLines.steady, .confident, "steady")
        case (6...9, _):
            (GazzaLines.bigShow, .confident, "bigShow")
        default:
            (GazzaLines.overwhelmed, .overwhelmed, "overwhelmed")
        }
    }

    /// A fixed pick for the situation, for places without a director to remember one.
    static func resting(open: Int, completed: Int, afterCurtain: Bool = false, drafting: Bool = false,
                        now: Date = Date(), calendar: Calendar = .current) -> Self {
        let (lines, pose, _) = repertoire(open: open, completed: completed, afterCurtain: afterCurtain,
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
            case .firstTask: GazzaLines.firstTask
            case .encore: GazzaLines.encore
            case .encoreGrows: GazzaLines.encoreGrows
            case .added: GazzaLines.added
            case .piling: GazzaLines.piling
            case .crowded: GazzaLines.crowded
            case .lateShift: GazzaLines.lateShift
            case .firstWin: GazzaLines.firstWin
            case .completed: GazzaLines.completed
            case .momentum: GazzaLines.momentum
            case .finale: GazzaLines.finale
            case .cleared: GazzaLines.cleared
            case .grandFinale: GazzaLines.grandFinale
            case .undone: GazzaLines.undone
            case .reordered: GazzaLines.reordered
            case .removed: GazzaLines.removed
            case .cutToCurtain: GazzaLines.cutToCurtain
            case .moreAfterTheBow: GazzaLines.moreAfterTheBow
            case .drafting: []
            case .cancelledShow: GazzaLines.cancelledShow
            case .edited: GazzaLines.edited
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
    /// Which lines have been heard, scene by scene, so each scene's lines come round like a
    /// deck: none again until all the others have had their turn.
    private let memory: GazzaMemory

    /// `remembering`: where heard lines are kept across launches. Nil keeps them only for
    /// this director's life, as tests want.
    init(remembering defaults: UserDefaults? = nil) {
        memory = GazzaMemory(defaults: defaults)
    }

    /// The quiet line for now, when no reaction is playing. `drafting`: a new task's row is
    /// open and being typed into.
    func resting(open: Int, completed: Int, drafting: Bool = false, now: Date = Date()) -> GazzaReaction {
        // Read, so a tap asking for another line (`anotherLine`) redraws whoever shows this one.
        _ = revision
        // Everything done with nothing open is the curtain, even straight after a launch.
        let curtain = afterCurtain || (open == 0 && completed > 0)
        let (lines, pose, scene) = GazzaReaction.repertoire(open: open, completed: completed, afterCurtain: curtain,
                                                            drafting: drafting, hour: .init(now, calendar: calendar))
        let day = calendar.ordinality(of: .day, in: .era, for: now) ?? 0
        let situation = "\(day)|" + lines.joined(separator: "|")
        if let pick = restingPick, pick.situation == situation {
            return GazzaReaction(line: pick.line, pose: pose)
        }
        // A new situation: the next unheard line of its deck, but not one Gazza has only just said.
        let line = memory.pick(from: lines, in: "rest." + scene,
                               avoiding: [restingPick?.line, recent.last].compactMap { $0 })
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
        let line = memory.pick(from: scene.lines, in: "\(scene)", avoiding: recent)
        recent.append(line)
        if recent.count > 16 { recent.removeFirst() }
        reaction = GazzaReaction(line: line, pose: scene.pose)
        revision += 1
        lastReaction = now
        lastHeard[scene] = now
    }

    func settle() { reaction = nil }
}

/// Which of Gazza's lines have been heard, per scene. Each scene's lines are dealt like a
/// deck: a line comes back only once every other line of its scene has been said, and a new
/// round never opens with the last few of the previous one. Kept in `defaults` when given,
/// so a relaunch doesn't start the deck over. Holds lines only, never anything about tasks.
@MainActor
final class GazzaMemory {
    static let key = "gazzaHeardLines"
    private let defaults: UserDefaults?
    private var heard: [String: [String]]

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        heard = defaults?.dictionary(forKey: Self.key) as? [String: [String]] ?? [:]
    }

    /// The next line for `scene`, preferring one not in `recent` (said lately in any scene).
    func pick(from lines: [String], in scene: String, avoiding recent: [String] = []) -> String {
        guard !lines.isEmpty else { return "" }
        // Lines since removed from the repertoire are forgotten.
        var said = (heard[scene] ?? []).filter(lines.contains)
        var fresh = lines.filter { !said.contains($0) }
        if fresh.isEmpty {
            said = Array(said.suffix(min(3, lines.count - 1)))
            fresh = lines.filter { !said.contains($0) }
        }
        let line = fresh.filter { !recent.contains($0) }.randomElement() ?? fresh.randomElement() ?? lines[0]
        said.append(line)
        heard[scene] = said
        defaults?.set(heard, forKey: Self.key)
        return line
    }
}
