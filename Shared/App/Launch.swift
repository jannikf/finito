import Foundation

/// Launch arguments that put the app in a known state, for screenshots, UI tests and the
/// App Review walkthrough. Demo and test launches never save or sync anything.
enum LaunchFlag: String {
    /// Sample tasks and history, kept in memory only.
    case demo = "-FinitoDemo"
    /// With `demo`: start from an empty list instead of the sample tasks.
    case empty = "-FinitoEmpty"
    /// Sample-list variants: a crowded list, one long enough to scroll, one task left, none left.
    case crowded = "-FinitoCrowded"
    case long = "-FinitoLong"
    case finale = "-FinitoFinale"
    case cleared = "-FinitoCleared"
    /// The sample history with nothing finished yet today.
    case nothingToday = "-FinitoNothingToday"
    /// Leave the sample trash empty.
    case emptyTrash = "-FinitoEmptyTrash"
    /// iPhone and Mac: open on the Completed page.
    case showCompleted = "-FinitoShowCompleted"
    /// The Undo slip waits to be tapped instead of going away by itself.
    case holdUndo = "-FinitoHoldUndo"
    /// iPhone: show the welcome guide again.
    case onboarding = "-FinitoOnboarding"
    /// iPhone: pretend changing the app icon failed.
    case iconError = "-FinitoIconError"
    /// Mac: open the panel at launch.
    case showPanel = "-FinitoShowPanel"
    /// Mac, direct-download build: play an update's progress window with a pretend download.
    case updateProgress = "-FinitoUpdateProgress"
    /// Mac, direct-download build: greet as if Finito had just been updated.
    case updated = "-FinitoUpdated"
}

enum Launch {
    static func has(_ flag: LaunchFlag) -> Bool {
        ProcessInfo.processInfo.arguments.contains(flag.rawValue)
    }

    static var isTesting: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    static var isDemo: Bool { has(.demo) }

    /// Content that is never saved or synced.
    static var isEphemeral: Bool { isDemo || isTesting }
}

extension FinitoStore {
    /// The store the app starts with: the saved one, or for demo and test launches, sample
    /// tasks (or an empty list) that are never written to disk.
    static func forLaunch() -> FinitoStore {
        guard Launch.isEphemeral else {
            FinitoPersistence.moveIntoSharedContainer()
            return FinitoStore(persistence: .standard)
        }
        return Launch.isDemo && !Launch.has(.empty) ? .demo() : FinitoStore(persistence: nil)
    }
}
