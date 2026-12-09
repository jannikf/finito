import Foundation

/// The folder the app and its widget share (an App Group), and the iCloud container both use.
enum SharedContainer {
    #if os(macOS)
    /// On the Mac a group named after the team needs no registration and works in and out
    /// of the App Sandbox (the direct-download build has none).
    static let groupID = "37GC6X887W.app.finito.Finito"
    #else
    static let groupID = "group.app.finito.Finito"
    #endif

    static let cloudContainerID = "iCloud.app.finito.Finito"

    /// Nil when the build carries no App Group (an unsigned local build), so callers fall
    /// back to the app's own folder.
    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }
}
