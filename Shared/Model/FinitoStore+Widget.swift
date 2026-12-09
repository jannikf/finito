import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

extension FinitoStore {
    /// Files the tasks ticked off in the widget since the app last looked. One iCloud already
    /// has (the widget sent it) isn't sent again; one it couldn't send goes out with the
    /// app's own changes. A tick for a task that's gone (finished on another device) is
    /// simply dropped.
    func applyWidgetTicks() {
        guard hasPersistence else { return }
        let ticks = WidgetTicks.all()
        guard !ticks.isEmpty else { return }
        for tick in ticks where task(tick.taskID) != nil {
            file(tick.taskID, filedID: tick.filedID, at: tick.filedAt, syncs: !tick.sent)
        }
        // The task file is written before the ticks go, so the widget never shows a ticked
        // task again in between.
        FinitoPersistence.flush()
        for tick in ticks { WidgetTicks.remove(tick.taskID) }
    }
}

extension FinitoStore {
    /// Puts the tasks added from the share sheet at the end of Today. One iCloud already has
    /// isn't sent again; one that arrived from iCloud first is already here and just cleared.
    func applySharedTasks() {
        guard hasPersistence else { return }
        let shared = SharedTasks.all().sorted { $0.task.createdAt < $1.task.createdAt }
        guard !shared.isEmpty else { return }
        for item in shared where task(item.task.id) == nil {
            appendShared(item.task, syncs: !item.sent)
        }
        FinitoPersistence.flush()
        for item in shared { SharedTasks.remove(item.task.id) }
    }
}

/// Asks the widgets to redraw after the task file changes, a moment later so a burst of
/// changes redraws them once.
@MainActor
enum WidgetRefresh {
    private static var pending: DispatchWorkItem?

    static func soon() {
        #if canImport(WidgetKit)
        pending?.cancel()
        let work = DispatchWorkItem {
            FinitoPersistence.flush()
            WidgetCenter.shared.reloadAllTimelines()
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
        #endif
    }
}

/// Hears the widget leave a tick, so an app that is already running files it right away.
@MainActor
enum WidgetTickListener {
    private static var handler: (@MainActor () -> Void)?

    static func start(_ handler: @escaping @MainActor () -> Void) {
        guard self.handler == nil else { self.handler = handler; return }
        self.handler = handler
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), nil,
            // A moment later, so the widget shows the tick before the app's redraw drops the row.
            { _, _, _, _, _ in
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(1.5))
                    WidgetTickListener.handler?()
                }
            },
            WidgetTicks.notificationName as CFString, nil, .deliverImmediately)
    }
}
