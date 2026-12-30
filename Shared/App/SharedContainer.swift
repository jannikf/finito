import Foundation

/// The folder the app and its widget share (an App Group), and the iCloud container both use.
enum SharedContainer {
    #if os(macOS)
    /// On the Mac a group named after the team needs no registration and works in and out
    /// of the App Sandbox (the direct-download build has none).
    #if DEBUG
    /// Finito Dev keeps its tasks apart from an installed Finito's (see project.yml).
    static let groupID = "37GC6X887W.app.finito.Finito.debug"
    #else
    static let groupID = "37GC6X887W.app.finito.Finito"
    #endif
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
