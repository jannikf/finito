import EventKit
import Foundation
import Observation

/// Suggests which task to do next, from the time of day, the tasks' estimates and, if the
/// calendar may be read, when the next event starts. All of it on the device; off until it's
/// turned on in Settings.
enum UpNextAdvisor {
    struct Suggestion: Equatable {
        let taskID: UUID
        let reason: Reason
    }

    enum Reason: Equatable {
        /// Up Next won't fit before the next event; this one will.
        case fitsBefore(Date)
        /// Late in the day: something quick rather than a big one.
        case quickOne
        /// Early, while fresh: a big one before the small ones.
        case bigOne
    }

    /// Gaps shorter than this aren't worth filling; longer ones aren't a squeeze.
    static let gapRange = 5...240

    static func suggest(tasks: [TaskItem], now: Date, nextEvent: Date?, calendar: Calendar) -> Suggestion? {
        guard let first = tasks.first, let firstMinutes = first.estimate, tasks.count >= 2 else { return nil }
        let rest = tasks.dropFirst().filter { $0.estimate != nil }
        if let nextEvent {
            let gap = Int(nextEvent.timeIntervalSince(now) / 60)
            if gapRange.contains(gap) {
                guard firstMinutes > gap else { return nil }
                // The biggest one that still fits.
                let fits = rest.filter { $0.estimate! <= gap }
                guard let best = fits.max(by: { $0.estimate! < $1.estimate! }) else { return nil }
                return Suggestion(taskID: best.id, reason: .fitsBefore(nextEvent))
            }
        }
        let hour = calendar.component(.hour, from: now)
        if hour >= 19, firstMinutes >= 60,
           let quick = rest.filter({ $0.estimate! <= 15 }).min(by: { $0.estimate! < $1.estimate! }) {
            return Suggestion(taskID: quick.id, reason: .quickOne)
        }
        if (5..<12).contains(hour), firstMinutes <= 15,
           let big = rest.filter({ $0.estimate! >= 60 }).max(by: { $0.estimate! < $1.estimate! }) {
            return Suggestion(taskID: big.id, reason: .bigOne)
        }
        return nil
    }

    /// The few words on the chip.
    static func label(_ reason: Reason) -> String {
        switch reason {
        case .fitsBefore(let date):
            String(localized: "Fits before \(date.formatted(date: .omitted, time: .shortened))")
        case .quickOne: String(localized: "Quick one")
        case .bigOne: String(localized: "Big one first")
        }
    }

    /// For VoiceOver: why, and what tapping does.
    static func spoken(_ reason: Reason) -> String {
        switch reason {
        case .fitsBefore(let date):
            String(localized: "Suggested for Up Next: it fits before your next event at \(date.formatted(date: .omitted, time: .shortened))")
        case .quickOne: String(localized: "Suggested for Up Next: a quick one for the end of the day")
        case .bigOne: String(localized: "Suggested for Up Next: a big one while the day is fresh")
        }
    }
}

/// When the next event in the calendar starts today, if the calendar may be read. Asked
/// for only when Up Next suggestions are turned on.
@MainActor
@Observable
final class UpNextCalendar {
    static let shared = UpNextCalendar()

    private(set) var nextEvent: Date?
    /// Today's meetings still to come, soonest first: for prep tasks (#15).
    private(set) var meetings: [MeetingPrep.Meeting] = []
    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var observer: NSObjectProtocol?

    var mayRead: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    /// Asks to read the calendar (once; the system remembers), then looks.
    func requestAccess() async {
        if EKEventStore.authorizationStatus(for: .event) == .notDetermined {
            _ = try? await store.requestFullAccessToEvents()
        }
        refresh()
    }

    /// Looks again: the next timed event starting between now and the end of today.
    func refresh(now: Date = Date(), calendar: Calendar = .current) {
        if observer == nil {
            observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store,
                                                              queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        guard mayRead, let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else {
            nextEvent = nil
            if !meetings.isEmpty { meetings = [] }
            return
        }
        let events = store.events(matching: store.predicateForEvents(withStart: now, end: end, calendars: nil))
        let busy = events.filter { !$0.isAllDay && $0.startDate > now && $0.availability != .free }
        let next = busy.map(\.startDate).min()
        if next != nextEvent { nextEvent = next }
        // A meeting: someone else is invited.
        let found = busy.filter(\.hasAttendees).sorted { $0.startDate < $1.startDate }.map {
            MeetingPrep.Meeting(key: MeetingPrep.key(eventID: $0.eventIdentifier ?? $0.calendarItemIdentifier,
                                                    start: $0.startDate),
                                title: ($0.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                                start: $0.startDate)
        }
        if found != meetings { meetings = found }
    }
}
