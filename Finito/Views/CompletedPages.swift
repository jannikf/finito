import SwiftUI
import UIKit

let sketchInset: CGFloat = 23

struct SketchPage<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    var backTitle: LocalizedStringKey = "Back"
    var trailing: (title: String, action: () -> Void)? = nil
    var headerID: String? = nil
    var showsWordmark = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            SketchNavHeader(title: title, subtitle: subtitle, back: back, backTitle: backTitle, trailing: trailing,
                            showsWordmark: showsWordmark)
                .padding(.top, 7)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(headerID ?? "")
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .fadesUnderHeader()
        }
        .background { SketchPaper().ignoresSafeArea() }
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct FinishedRows: View {
    let items: [FiledItem]
    var compact = false

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items.reversed()) { item in
                ArchivedTaskRow(title: item.title, time: item.filedAt, verticalPadding: compact ? 7 : 10)
            }
        }
    }
}

struct CompletedTasksView: View {
    let onToday: () -> Void
    let onOpenDay: (ArchiveDay) -> Void
    let onOpenAllDays: () -> Void
    @Environment(FinitoStore.self) private var store

    var body: some View {
        // Today is the page to the left, so the way back sits on the left too. The wordmark
        // stays on Today: after "‹ Today" it would read as part of the link.
        SketchPage(title: "Completed", back: onToday, backTitle: "Today", headerID: "completedTasksHeader",
                   showsWordmark: false) {
            ScrollView {
                if store.filedToday.isEmpty && store.tasks.isEmpty && store.earlierDays.isEmpty {
                    CompletedEmptyState()
                        .padding(.horizontal, sketchInset)
                        // Centred on the page as a whole, not just the room under the title.
                        .padding(.bottom, 160)
                        .containerRelativeFrame(.vertical)
                } else {
                VStack(alignment: .leading, spacing: 0) {
                    CompletedOverview(count: store.filedToday.count)
                    if !store.filedToday.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Finished")
                                .font(Theme.text(19, .bold))
                                .accessibilityAddTraits(.isHeader)
                            FinishedRows(items: store.filedToday, compact: true)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .notebookCard(tilted: false)
                    }
                    if !store.tasks.isEmpty {
                        Text("Still open · \(store.tasks.count)")
                            .font(Theme.text(19, .bold))
                            .foregroundStyle(Theme.ink)
                            .padding(.top, 20)
                            .accessibilityAddTraits(.isHeader)
                        VStack(spacing: 0) {
                            ForEach(store.tasks) { task in
                                HStack(alignment: .top, spacing: 15) {
                                    SketchCheck(size: 20).padding(.top, 2)
                                    Text(task.title)
                                        .font(Theme.text(16, .medium))
                                        .foregroundStyle(Theme.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 5)
                                .overlay(alignment: .bottom) { SketchRule(opacity: 0.45).padding(.leading, 35) }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(task.title), still open")
                            }
                        }
                    }
                    if !store.earlierDays.isEmpty {
                        EarlierSection(days: store.earlierDays, today: store.today, calendar: store.calendar,
                                       openDay: onOpenDay, openAllDays: onOpenAllDays)
                            .padding(.top, 18)
                    }
                }
                .padding(.horizontal, sketchInset)
                .padding(.bottom, 28)
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

struct AllDaysView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var openDay: ArchiveDay?

    var body: some View {
        SketchPage(title: "All days", back: { dismiss() }, headerID: "allDaysHeader") {
            ScrollView {
                VStack(spacing: 28) {
                    HistoryList(days: store.earlierDays, calendar: store.calendar) { openDay = $0 }
                    ReferenceGazza(asset: "GazzaLounging").frame(height: 110)
                }
                .padding(.horizontal, sketchInset)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
    }
}

struct ArchiveDayView: View {
    let day: ArchiveDay
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SketchPage(title: day.day.formatted(.dateTime.weekday(.wide)),
                   subtitle: "\(day.day.formatted(.dateTime.day().month(.wide))) · \(day.items.count) completed",
                   back: { dismiss() }, headerID: "pastDayHeader") {
            ScrollView {
                VStack(spacing: 0) {
                    ArchiveSpot()
                    FinishedRows(items: day.items)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .notebookCard(tilted: false)
                        .overGazza()
                }
                .padding(.horizontal, sketchInset)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
    }
}
