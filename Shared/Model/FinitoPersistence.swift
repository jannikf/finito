import Foundation

/// Reads and writes tasks and history as a small JSON file. Writes happen in order on a
/// background queue, so a long history never holds up the main thread.
struct FinitoPersistence: Sendable {
    let url: URL

    private static let writer = DispatchQueue(label: "app.finito.persistence", qos: .utility)

    /// Waits for writes still in flight, e.g. before the app is suspended.
    static func flush() { writer.sync {} }

    /// Where the tasks live: the folder the app shares with its widget, or, in a build
    /// without one, the app's own folder.
    static var directory: URL {
        guard let shared = SharedContainer.url else { return appDirectory }
        try? FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        return shared
    }

    /// Before 1.4 the tasks lived in the app's own folder, out of the widget's reach. Moves the
    /// task file and the sync bookkeeping into the shared folder, once. Only the app calls it.
    static func moveIntoSharedContainer() {
        guard let shared = SharedContainer.url else { return }
        let fm = FileManager.default
        let old = appDirectory
        guard old.standardizedFileURL != shared.standardizedFileURL,
              !fm.fileExists(atPath: shared.appendingPathComponent(fileName).path),
              fm.fileExists(atPath: old.appendingPathComponent(fileName).path) else { return }
        try? fm.createDirectory(at: shared, withIntermediateDirectories: true)
        let names = (try? fm.contentsOfDirectory(atPath: old.path)) ?? []
        for name in names where name == fileName || (name.hasPrefix("sync-state") && name.hasSuffix(".json")) {
            try? fm.moveItem(at: old.appendingPathComponent(name), to: shared.appendingPathComponent(name))
        }
    }

    private static let fileName = "finito.json"

    private static var appDirectory: URL {
        var dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        #if os(macOS)
        // Outside the App Sandbox (the direct-download Mac build) Application Support is
        // shared by every app, so keep Finito's files in a folder of their own.
        if ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] == nil {
            dir.appendPathComponent(Bundle.main.bundleIdentifier ?? "app.finito.Finito.mac", isDirectory: true)
        }
        #endif
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var standard: FinitoPersistence {
        FinitoPersistence(url: directory.appendingPathComponent(fileName))
    }

    func load() -> FinitoSnapshot? {
        Self.flush()
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(FinitoSnapshot.self, from: data)
    }

    func save(_ snapshot: FinitoSnapshot) {
        let url = url
        Self.writer.async {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            guard let data = try? encoder.encode(snapshot) else { return }
            // Readable after first unlock so iCloud changes can be saved while the phone is locked.
            try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }
}
