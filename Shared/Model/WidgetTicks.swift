import Foundation

/// A task ticked off in the widget. The app is the only one that writes the task file, so
/// the widget leaves each tick here for the app to file, and sends it to iCloud itself in
/// the meantime, so other devices hear of it at once.
struct WidgetTick: Codable, Equatable, Sendable {
    var taskID: UUID
    /// The completed task's id, chosen by the widget so the app files it under the same one.
    var filedID: UUID
    var title: String
    var createdAt: Date
    var filedAt: Date
    /// iCloud already has it, so the app files it without sending it again.
    var sent = false

    var filed: FiledItem { FiledItem(id: filedID, title: title, createdAt: createdAt, filedAt: filedAt) }
}

/// The ticks waiting for the app: one small file each, so the widget adding one and the app
/// clearing another never write the same file.
enum WidgetTicks {
    static var directory: URL {
        let dir = FinitoPersistence.directory.appendingPathComponent("WidgetTicks", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Posted between processes when a tick is left, so a running Mac app files it at once.
    static let notificationName = "app.finito.widgetTicked"

    static func save(_ tick: WidgetTick) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(tick) else { return }
        try? data.write(to: url(for: tick.taskID), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func all() -> [WidgetTick] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "json" }.compactMap { file in
            (try? Data(contentsOf: file)).flatMap { try? decoder.decode(WidgetTick.self, from: $0) }
        }
    }

    /// Records that iCloud has the tick, unless the app has filed it in the meantime.
    static func markSent(_ taskID: UUID) {
        guard var tick = all().first(where: { $0.taskID == taskID }) else { return }
        tick.sent = true
        save(tick)
    }

    static func remove(_ taskID: UUID) {
        try? FileManager.default.removeItem(at: url(for: taskID))
    }

    static func announce() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(center, CFNotificationName(notificationName as CFString), nil, nil, true)
    }

    private static func url(for taskID: UUID) -> URL {
        directory.appendingPathComponent(taskID.uuidString).appendingPathExtension("json")
    }
}
