import Foundation

/// Reads and writes tasks and history as a small JSON file. Writes happen in order on a
/// background queue, so a long history never holds up the main thread.
struct FinitoPersistence: Sendable {
    let url: URL

    private static let writer = DispatchQueue(label: "app.finito.persistence", qos: .utility)

    /// Waits for writes still in flight, e.g. before the app is suspended.
    static func flush() { writer.sync {} }

    static var directory: URL {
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
        FinitoPersistence(url: directory.appendingPathComponent("finito.json"))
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
