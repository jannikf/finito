import Foundation

/// A task added from the share sheet. As with a widget tick, the app is the only one that
/// writes the task file, so the share extension leaves the task here for the app to put on
/// Today, and sends it to iCloud itself in the meantime.
struct SharedTask: Codable, Equatable, Sendable {
    var task: TaskItem
    /// iCloud already has it, so the app adds it without sending it again.
    var sent = false
}

/// The tasks waiting for the app: one small file each, as `WidgetTicks` keeps them.
enum SharedTasks {
    static var directory: URL {
        let dir = FinitoPersistence.directory.appendingPathComponent("SharedTasks", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func save(_ shared: SharedTask) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(shared) else { return }
        try? data.write(to: url(for: shared.task.id), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func all() -> [SharedTask] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.compactMap { file in
            (try? Data(contentsOf: file)).flatMap { try? decoder.decode(SharedTask.self, from: $0) }
        }
    }

    static func markSent(_ id: UUID) {
        guard var shared = all().first(where: { $0.task.id == id }) else { return }
        shared.sent = true
        save(shared)
    }

    static func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
    }

    private static func url(for id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
    }

    /// What a share becomes as a task title: the text shared, or a link's page title, with the
    /// link's site after it so it can be found again; the bare address when there's nothing else.
    static func title(text: String?, url: URL?) -> String {
        let text = (text ?? "").split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: " ")
        guard let url, url.scheme?.hasPrefix("http") == true else { return text }
        let site = url.host().map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 } ?? url.absoluteString
        if text.isEmpty || text == url.absoluteString { return url.absoluteString }
        return text.localizedCaseInsensitiveContains(site) ? text : "\(text) · \(site)"
    }
}
