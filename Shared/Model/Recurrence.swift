import CryptoKit
import Foundation

/// How often a task comes back.
enum RepeatRule: Codable, Hashable, Sendable {
    case daily
    /// Monday to Friday.
    case weekdays
    /// On one day of the week: `Calendar` numbering, 1 is Sunday.
    case weekly(weekday: Int)
    /// On one date of the month; in shorter months, on the last day.
    case monthly(day: Int)

    /// Whether a copy is due on `day`.
    func isDue(on day: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: day)
        switch self {
        case .daily:
            return true
        case .weekdays:
            return (2...6).contains(weekday)
        case .weekly(let wanted):
            return weekday == wanted
        case .monthly(let wanted):
            let date = calendar.component(.day, from: day)
            let last = calendar.range(of: .day, in: .month, for: day)?.count ?? 31
            return date == min(wanted, last)
        }
    }

    /// For CloudKit: "daily", "weekdays", "weekly:2", "monthly:15".
    var storedValue: String {
        switch self {
        case .daily: "daily"
        case .weekdays: "weekdays"
        case .weekly(let weekday): "weekly:\(weekday)"
        case .monthly(let day): "monthly:\(day)"
        }
    }

    init?(storedValue: String) {
        let parts = storedValue.split(separator: ":")
        switch (parts.first, parts.count > 1 ? Int(parts[1]) : nil) {
        case ("daily", _): self = .daily
        case ("weekdays", _): self = .weekdays
        case ("weekly", let weekday?) where (1...7).contains(weekday): self = .weekly(weekday: weekday)
        case ("monthly", let day?) where (1...31).contains(day): self = .monthly(day: day)
        default: return nil
        }
    }
}

/// A task that comes back: on each day its rule says, a fresh copy appears on Today. Finished
/// copies are filed like any task. Synced as a record of its own.
struct Recurrence: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    /// The copies' title; renaming a copy renames the ones to come.
    var title: String
    var rule: RepeatRule
    var createdAt: Date
    /// The last day a copy was added (or the repeat was set, which counts as that day's).
    /// No copy is added for that day or before.
    var lastDay: Date

    /// The id of the copy for `day`, the same on every device, so two devices adding the same
    /// day's copy before they sync make one task in iCloud, not two.
    func copyID(for day: Date, calendar: Calendar) -> UUID {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        let key = "\(id.uuidString)/\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
        var bytes = Array(SHA256.hash(data: Data(key.utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50  // version 5 (name-based)
        bytes[8] = (bytes[8] & 0x3F) | 0x80  // RFC 4122 variant
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    /// Whether a copy is due today: on a due day since `lastDay`. Days the app wasn't opened
    /// still count, but only one copy is added for them (looking back a month at most).
    func isDue(today: Date, calendar: Calendar) -> Bool {
        guard today > lastDay else { return false }
        let earliest = max(calendar.date(byAdding: .day, value: 1, to: lastDay) ?? today,
                           calendar.date(byAdding: .day, value: -31, to: today) ?? today)
        var day = calendar.startOfDay(for: earliest)
        while day <= today {
            if rule.isDue(on: day, calendar: calendar) { return true }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return false
    }
}
