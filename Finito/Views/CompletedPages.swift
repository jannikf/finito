import SwiftUI

/// The page to the right of Today: today's finished and still-open tasks, and earlier days.
struct CompletedTasksView: View {
    let onToday: () -> Void
    let onOpenDay: (ArchiveDay) -> Void
    let onOpenAllDays: () -> Void

    var body: some View {
        // Today is the page to the left, so the way back sits on the left too. The wordmark
        // stays on Today: after "‹ Today" it would read as part of the link.
        SketchPage(title: "Completed", back: onToday, backTitle: "Today", headerID: "completedTasksHeader",
                   showsWordmark: false) {
            CompletedContent(metrics: .iPhone(inset: sketchInset), onOpenDay: onOpenDay, onOpenAllDays: onOpenAllDays)
        }
    }
}

struct AllDaysView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var openDay: ArchiveDay?

    var body: some View {
        SketchPage(title: "All days", back: { dismiss() }, headerID: "allDaysHeader") {
            AllDaysContent(metrics: .iPhone(inset: sketchInset)) { openDay = $0 }
        }
        .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
    }
}

struct ArchiveDayView: View {
    let opened: ArchiveDay
    @Environment(\.dismiss) private var dismiss
    @Environment(FinitoStore.self) private var store

    init(day: ArchiveDay) { opened = day }

    var body: some View {
        // Looked up afresh, so the count drops when a task is reopened from here.
        let day = store.archiveDay(opened.day) ?? ArchiveDay(day: opened.day, items: [])
        SketchPage(title: day.day.formatted(.dateTime.weekday(.wide)), subtitle: day.subtitle,
                   back: { dismiss() }, headerID: "pastDayHeader") {
            DayContent(day: day, metrics: .iPhone(inset: sketchInset))
        }
    }
}
