import Foundation

/// The parts of Finito that can be turned off in Settings → Advanced. All are on to start
/// with. Off hides the feature's controls; nothing that was made with it is lost, and what's
/// already planned, estimated or shared carries on.
enum Feature: String, CaseIterable, Sendable {
    /// Planning a task for tomorrow or a later day (Plan, the Mac's Do Tomorrow).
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

    /// Whether it's on; for code outside views (views use `@AppStorage(feature.key)`).
    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
}
