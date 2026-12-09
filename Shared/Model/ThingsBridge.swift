import Foundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Things (#13). Things has no API: a task goes there through its URL scheme
/// (things:///add), and comes here through Finito's own Shortcuts action, Add Task. A task
/// sent to Things leaves Finito for the trash, where it can be brought back.
@MainActor
enum ThingsBridge {
    private static let scheme = URL(string: "things:///")!

    /// Whether Things is on this device.
    static var isInstalled: Bool {
        #if os(macOS)
        NSWorkspace.shared.urlForApplication(toOpen: scheme) != nil
        #else
        UIApplication.shared.canOpenURL(scheme)
        #endif
    }

    /// Only a task of the user's own: a reminder or a shared task belongs elsewhere, and a
    /// repeat can't be said in the link.
    static func canSend(_ task: TaskItem) -> Bool {
        task.reminder == nil && task.list == nil && task.recurrenceID == nil
    }

    /// things:///add?title=…&when=…, with the day the task is planned for.
    nonisolated static func addURL(for task: TaskItem) -> URL {
        var items = [("title", task.title)]
        switch task.plan {
        case .day(let day): items.append(("when", day))
        case .someday: items.append(("when", "someday"))
        case nil: items.append(("when", "today"))
        }
        if let minutes = task.estimate {
            items.append(("notes", String(localized: "About \(Estimate.short(minutes))")))
        }
        // Encoded by hand: a "+" or "&" in a title must reach Things as itself.
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        let query = items.map { "\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&")
        return URL(string: "things:///add?" + query) ?? URL(string: "things:///add")!
    }

    /// Opens Things with the task added, then takes it out of Finito. Returns whether it went.
    @discardableResult
    static func send(_ id: UUID, in store: FinitoStore) -> Bool {
        guard let task = store.task(id) ?? store.laterTask(id), canSend(task) else { return false }
        let url = addURL(for: task)
        #if os(macOS)
        guard NSWorkspace.shared.open(url) else { return false }
        #else
        UIApplication.shared.open(url)
        #endif
        store.delete(id)
        return true
    }
}
