import Foundation

/// The parts of Finito that can be turned on and off in Settings → Advanced. Most are on to
/// start with; the ones that add to a simple list (see `startsOn`) wait to be asked for. Off hides the feature's controls; nothing that was made with it is lost, and what's
/// already planned, estimated or shared carries on.
enum Feature: String, CaseIterable, Sendable {
    /// Planning a task for a later day you pick (Plan). Postpone, in the task menu, is always on.
    case laterDays
    /// Putting a task on the Someday shelf.
    case someday
    /// Estimates on tasks, and Today saying when they add up to more than a day.
    case estimates
    /// The focus timer on Up Next.
    case focusTimer
    /// The shared list's place in Settings and in Plan.
    case sharedList
    /// Gazza's encore count when the list is cleared day after day.
    case encores
    /// Sharing a picture of the day once the list is done.
    case dayCard
    /// La Stagione, the year's review, under Completed.
    case season

    var key: String { "feature." + rawValue }

    /// Whether it's on before anyone has chosen.
    var startsOn: Bool {
        switch self {
        case .laterDays, .someday, .focusTimer: false
        default: true
        }
    }

    /// Each feature's starting value, registered at launch so every `@AppStorage(feature.key)`
    /// reads it too. The demo (and the UI tests, which run it) and the unit tests start with
    /// everything on, so they cover every feature.
    static var registeredDefaults: [String: Any] {
        Dictionary(uniqueKeysWithValues: allCases.map { ($0.key, Launch.isEphemeral || $0.startsOn) })
    }

    /// Whether it's on; for code outside views (views use `@AppStorage(feature.key)`).
    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? startsOn }
}
