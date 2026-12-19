import SwiftUI

/// The page to the right of Today: today's finished and still-open tasks, and earlier days.
struct CompletedTasksView: View {
    let onToday: () -> Void
    let onOpenDay: (ArchiveDay) -> Void
    let onOpenAllDays: () -> Void
    /// The fold, on the Duo opened up: see `CompletedContent.foldX`.
    var foldX: CGFloat? = nil
    /// Where the controls have a column of their own, its Completed icon turns back to Today.
    var sunTurnsBack = false

    var body: some View {
        // Today is the page to the left, so the way back sits on the left too. The wordmark
        // stays on Today: after "‹ Today" it would read as part of the link.
        // With the icon in a column to turn back, the page wears the wordmark like every other.
        SketchPage(title: String(localized: "Completed"), back: sunTurnsBack ? nil : onToday, backTitle: "Today",
                   headerID: "completedTasksHeader", showsWordmark: sunTurnsBack, titleScrolls: true) {
            CompletedContent(metrics: .iPhone(inset: sketchInset), onOpenDay: onOpenDay, onOpenAllDays: onOpenAllDays,
                             foldX: foldX, scrollingTitle: String(localized: "Completed"))
        }
    }
}

struct AllDaysView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var openDay: ArchiveDay?
    @State private var season: Int?

    var body: some View {
        SketchPage(title: String(localized: "All days"), back: { dismiss() }, headerID: "allDaysHeader") {
            AllDaysContent(metrics: .iPhone(inset: sketchInset), onOpenDay: { openDay = $0 },
                           onOpenSeason: { season = $0 })
        }
        .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
        .navigationDestination(item: $season) { SeasonView(year: $0) }
    }
}

/// La Stagione for a year, pushed from All days.
struct SeasonView: View {
    let year: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SketchPage(title: String(localized: "La Stagione"), back: { dismiss() }, headerID: "seasonHeader") {
            SeasonContent(year: year, metrics: .iPhone(inset: sketchInset))
        }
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
