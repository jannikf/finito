import SwiftUI
import UIKit

// Today's tray, all days and a past day, drawn after the Finito pencil sketches
// (i10–i17). Sizes and offsets follow the sketch drawing code on its 402 × 874 canvas,
// where the page inset is 23 pt.

/// The page margin of the sketches.
let sketchInset: CGFloat = 23

// MARK: - Page scaffolding

/// A sketch page: paper, the pencil header and the content below it. The header sits where
/// the sketches draw it (55 pt from the top of the screen) when the page fills the screen,
/// and a little below the top edge inside a sheet.
struct SketchPage<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    var trailing: (title: String, action: () -> Void)? = nil
    var headerID: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { g in
            let top = g.safeAreaInsets.top
            VStack(spacing: 0) {
                SketchNavHeader(title: title, subtitle: subtitle, back: back, trailing: trailing)
                    .padding(.top, top > 30 ? 55 - top : 16)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(headerID ?? "")
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .background { SketchPaper().ignoresSafeArea() }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Finished tasks, newest first, as struck-through rows with a pencil rule under each:
/// one row every 55 pt, as in the sketches' `archivedRows`.
private struct FinishedRows: View {
    let items: [FiledItem]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items.reversed()) { item in
                VStack(spacing: 0) {
                    ArchivedTaskRow(title: item.title, time: item.filedAt, showsRule: false)
                        .padding(.leading, 5)
                        .padding(.trailing, 2)
                        .padding(.bottom, 7)
                    SketchRule(opacity: 0.55).padding(.leading, 41)
                }
                .padding(.bottom, 5)
            }
        }
        .padding(.horizontal, sketchInset)
    }
}

/// Spot art from the asset catalogue, fitted like the sketches' `art(…)`.
private struct SpotArt: View {
    let name: String
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Image(decorative: name)
            .resizable()
            .scaledToFit()
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }
}

private func doneLabel(_ n: Int) -> String { "\(n) done" }

// MARK: - Today's tray (i10, i11)

/// Today's tray, the page left of Today: the day so far on a card, what's finished and what's
/// still open, and earlier days underneath.
struct TodayTrayView: View {
    let onToday: () -> Void
    let onOpenDay: (ArchiveDay) -> Void
    let onOpenAllDays: () -> Void

    @Environment(FinitoStore.self) private var store

    var body: some View {
        SketchPage(title: "Today’s tray", trailing: ("Today", onToday), headerID: "todayTrayHeader") {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let items = store.filedToday
                    TodayTrayCard(count: items.count)
                        .padding(.top, 28)
                    if !items.isEmpty {
                        SketchSectionLabel(title: "Finished")
                            .padding(.top, 30)
                        FinishedRows(items: items)
                            .padding(.horizontal, -sketchInset)
                            .padding(.top, 6)
                    }
                    if !store.tasks.isEmpty {
                        SketchSectionLabel(title: "Still open · \(store.tasks.count)")
                            .padding(.top, 30)
                        VStack(spacing: 0) {
                            ForEach(Array(store.tasks.enumerated()), id: \.element.id) { index, task in
                                openRow(task.title, last: index == store.tasks.count - 1)
                            }
                        }
                        .padding(.top, 12)
                    }
                    if !store.earlierDays.isEmpty {
                        EarlierSection(days: store.earlierDays, today: store.today, calendar: store.calendar,
                                       openDay: onOpenDay, openAllDays: onOpenAllDays)
                            .padding(.top, 34)
                    }
                }
                .padding(.horizontal, sketchInset)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func openRow(_ title: String, last: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                SketchCheck(size: 20)
                Text(title)
                    .font(Theme.text(17))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.leading, 4)
            .padding(.vertical, 10)
            SketchRule(opacity: last ? 0 : 0.47).padding(.leading, 40)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}

// MARK: - All days

/// Every earlier day, grouped by month.
struct AllDaysView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var openDay: ArchiveDay?

    var body: some View {
        let days = store.earlierDays
        SketchPage(title: "All days", subtitle: "\(days.doneCount) done",
                   back: { dismiss() }, headerID: "allDaysHeader") {
            ScrollView {
                HistoryList(days: days, calendar: store.calendar) { openDay = $0 }
                    .padding(.horizontal, sketchInset)
                    .padding(.top, 26)
                    .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .navigationDestination(item: $openDay) { ArchiveDayView(day: $0) }
    }
}

// MARK: - Past day (i14)

struct ArchiveDayView: View {
    let day: ArchiveDay
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SketchPage(title: day.day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)),
                   subtitle: doneLabel(day.items.count), back: { dismiss() }, headerID: "pastDayHeader") {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SpotArt(name: "PastDay", width: 303, height: 202)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 60)
                    Text("Finished tasks")
                        .font(Theme.text(26, .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, sketchInset)
                        .padding(.top, 26)
                    FinishedRows(items: day.items)
                        .padding(.top, 14)
                }
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
    }
}
