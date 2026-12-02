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

struct GazzaReaction: Equatable, Sendable {
    let line: String
    let pose: GazzaPose

    static func resting(open: Int, completed: Int) -> Self {
        if open >= 10 { return Self(line: "Ten tasks?! Have mercy!", pose: .overwhelmed) }
        if open == 1 { return Self(line: "The finale approaches.", pose: .excited) }
        if open == 0 {
            return completed > 0
                ? Self(line: "Magnifico. I’ll take the credit.", pose: .satisfied)
                : Self(line: "Well? I cleared my schedule.", pose: .sceptical)
        }
        return Self(line: "One at a time, darling.", pose: .confident)
    }
}

/// Local UI events only. No task title is accepted, inspected, stored, or quoted.
/// Sync, launches, panel reveals and history browsing never start a fresh performance.
@MainActor
@Observable
final class GazzaDirector {
    enum Event: CaseIterable {
        case firstTask, added, crowded, completed, momentum, finale, cleared, undone, reordered, removed, edited

        var pose: GazzaPose {
            switch self {
            case .firstTask, .edited: .confident
            case .added, .undone, .removed: .sceptical
            case .crowded: .overwhelmed
            case .completed, .momentum: .proud
            case .finale, .reordered: .excited
            case .cleared: .dramatic
            }
        }

        var lines: [String] {
            switch self {
            case .firstTask: [
                "Ah. The opening act.", "Finally. A plot.", "We have a programme.",
                "Every masterpiece needs a beginning.", "Places, everyone."
            ]
            case .added: [
                "Another task? An encore, then.", "I shall need a larger dressing room.",
                "The programme grows.", "A new supporting role.", "A breath between acts. Please."
            ]
            case .crowded: [
                "Ten tasks?! Have mercy!", "This was supposed to be a matinée.",
                "Fetch my fainting couch.", "My agent will hear of this.", "An opera in far too many acts."
            ]
            case .completed: [
                "One down. I’ll allow it.", "Effortless. From where I’m standing.",
                "A small triumph. Applause is appropriate.", "An elegant exit.",
                "I knew my presence would help.", "Bravo. A tasteful amount of effort."
            ]
            case .momentum: [
                "Now we have tempo.", "Look at us. Mostly you.", "The audience is warming up.",
                "A little virtuosity. At last.", "Do carry on. I’m enjoying this."
            ]
            case .finale: [
                "The finale approaches.", "One more. Make it theatrical.",
                "I can hear the applause already.", "Save something for the final bow.", "The last act, darling."
            ]
            case .cleared: [
                "Magnifico. I’ll take the credit.", "Flowers may be left by the door.",
                "I shall accept the applause.", "A standing ovation seems reasonable.",
                "The critics are speechless.", "Finito! You were an excellent supporting cast."
            ]
            case .undone: [
                "I already took my bow.", "A surprise second act.", "Back by questionable demand.",
                "An encore? How unexpected.", "The curtain was practically down."
            ]
            case .reordered: [
                "A change in the programme.", "A new leading role.", "The casting has changed.",
                "An inspired rearrangement.", "As artistic director, I approve."
            ]
            case .removed: [
                "An artistic cut.", "We shall never speak of it.", "A tighter production.",
                "Some roles are not meant to be.", "I had my reservations."
            ]
            case .edited: [
                "A revision to the libretto.", "Le mot juste. Naturally.",
                "We polish the performance.", "A small rewrite. Very professional.", "Much better diction."
            ]
            }
        }
    }

    private(set) var reaction: GazzaReaction?
    private(set) var revision = 0
    @ObservationIgnored private var recent: [String] = []
    @ObservationIgnored private var lastOrdinaryReaction = Date.distantPast
    @ObservationIgnored private var lastCompletion = Date.distantPast

    func respond(to event: Event, open: Int, now: Date = Date()) {
        var event = event
        if event == .added {
            if open >= 10 { event = .crowded }
            else if open == 1 { event = .firstTask }
        } else if event == .completed {
            if open == 0 { event = .cleared }
            else if open == 1 { event = .finale }
            else if now.timeIntervalSince(lastCompletion) < 15 { event = .momentum }
            lastCompletion = now
        }
        let important = event == .cleared || event == .finale || event == .crowded || event == .undone
        // Fast entry and completion stay fast. A reaction never interrupts typing or taps.
        guard important || now.timeIntervalSince(lastOrdinaryReaction) >= 3 else { return }
        let choices = event.lines.filter { !recent.contains($0) }
        // Once a small category is exhausted, reuse its least-recently heard line.
        // Random fallback could otherwise repeat the very last line.
        let line = choices.randomElement() ?? event.lines.min {
            (recent.lastIndex(of: $0) ?? -1) < (recent.lastIndex(of: $1) ?? -1)
        } ?? event.lines[0]
        recent.append(line)
        if recent.count > 16 { recent.removeFirst() }
        reaction = GazzaReaction(line: line, pose: event.pose)
        revision += 1
        lastOrdinaryReaction = now
    }

    func settle() { reaction = nil }
}
