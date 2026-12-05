import SwiftUI

// The Completed pages' content, the same on iPhone and Mac: today's finished and still-open
// tasks with earlier days below, every earlier day, and one past day. Each platform wraps
// them in its own page chrome and navigation; the Mac's panel is more compact.

/// The measurements that differ between the iPhone's pages and the Mac panel's.
struct CompletedMetrics {
    var compact: Bool
    var inset: CGFloat

    static func iPhone(inset: CGFloat) -> CompletedMetrics { CompletedMetrics(compact: false, inset: inset) }
    static func mac(inset: CGFloat) -> CompletedMetrics { CompletedMetrics(compact: true, inset: inset) }

    var scrollIndicators: ScrollIndicatorVisibility { compact ? .never : .hidden }
}

extension ArchiveDay {
    /// "12 March · 4 completed": under a past day's title.
    var subtitle: String {
        "\(day.formatted(.dateTime.day().month(.wide))) · \(items.count) completed"
    }
}

/// Today's Completed page: the day so far on a card, what's finished and what's still open,
/// and earlier days underneath.
struct CompletedContent: View {
    let metrics: CompletedMetrics
    let onOpenDay: (ArchiveDay) -> Void
    let onOpenAllDays: () -> Void
    @Environment(FinitoStore.self) private var store

    var body: some View {
        let compact = metrics.compact
        ScrollView {
            if store.filedToday.isEmpty && store.tasks.isEmpty && store.earlierDays.isEmpty {
                CompletedEmptyState(compact: compact)
                    .padding(.horizontal, metrics.inset)
                    // Centred on the page as a whole, not just the room under the title.
                    .padding(.bottom, compact ? 90 : 160)
                    .containerRelativeFrame(.vertical)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    CompletedOverview(count: store.filedToday.count, compact: compact)
                    if !store.filedToday.isEmpty { finished }
                    if !store.tasks.isEmpty { stillOpen }
                    if !store.earlierDays.isEmpty {
                        EarlierSection(days: store.earlierDays, today: store.today, calendar: store.calendar,
                                       compact: compact, openDay: onOpenDay, openAllDays: onOpenAllDays)
                            .padding(.top, compact ? 30 : 18)
                    }
                }
                .padding(.horizontal, metrics.inset)
                .padding(.bottom, 28)
            }
        }
        .scrollIndicators(metrics.scrollIndicators)
    }

    private var finished: some View {
        VStack(alignment: .leading, spacing: metrics.compact ? 5 : 3) {
            Text("Finished")
                .font(Theme.text(19, .bold))
                .accessibilityAddTraits(.isHeader)
            FinishedList(items: store.filedToday, metrics: metrics, tight: true)
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, metrics.compact ? 14 : 10)
        .notebookCard(tilted: false)
    }

    @ViewBuilder
    private var stillOpen: some View {
        let title = String(localized: "Still open · \(store.tasks.count)")
        if metrics.compact {
            SketchSectionLabel(title: title).padding(.top, 24)
        } else {
            Text(title)
                .font(Theme.text(19, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.top, 20)
                .accessibilityAddTraits(.isHeader)
        }
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(store.tasks.enumerated()), id: \.element.id) { index, task in
                OpenTaskRow(title: task.title, compact: metrics.compact, showsRule: index < store.tasks.count - 1)
            }
        }
        .padding(.top, metrics.compact ? 12 : 0)
    }
}

/// Every earlier day, grouped by month.
struct AllDaysContent: View {
    let metrics: CompletedMetrics
    let onOpenDay: (ArchiveDay) -> Void
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                HistoryList(days: store.earlierDays, calendar: store.calendar,
                            rowHeight: metrics.compact ? 40 : 50, open: onOpenDay)
                ReferenceGazza(asset: "GazzaLounging").frame(height: 110)
            }
            .padding(.horizontal, metrics.inset)
            .padding(.top, 24)
            .padding(.bottom, metrics.compact ? 28 : 24)
        }
        .scrollIndicators(metrics.scrollIndicators)
    }
}

/// One past day's finished tasks, on a card over Gazza.
struct DayContent: View {
    let day: ArchiveDay
    let metrics: CompletedMetrics
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ArchiveSpot(compact: metrics.compact)
                // Looked up afresh, so a task reopened here leaves the list.
                FinishedList(items: store.archiveDay(day.day)?.items ?? [], metrics: metrics)
                    .padding(.horizontal, metrics.compact ? 10 : 14)
                    .padding(.vertical, 6)
                    .notebookCard(tilted: false)
                    .overGazza()
            }
            .padding(.horizontal, metrics.inset)
            .padding(.bottom, 28)
        }
        .scrollIndicators(metrics.scrollIndicators)
    }
}

/// Finished tasks, newest first, ruled like the sketch's archive rows. `items` are oldest first.
private struct FinishedList: View {
    let items: [FiledItem]
    let metrics: CompletedMetrics
    /// Today's card, where the iPhone's rows sit closer together.
    var tight = false
    @Environment(FinitoStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.reversed()) { item in
                if metrics.compact {
                    ArchivedTaskRow(title: item.title, time: item.filedAt, onReopen: { reopen(item) })
                        .padding(.leading, 5)
                        .padding(.bottom, 2)
                } else {
                    ArchivedTaskRow(title: item.title, time: item.filedAt, verticalPadding: tight ? 7 : 10,
                                    onReopen: { reopen(item) })
                }
            }
        }
    }

    private func reopen(_ item: FiledItem) {
        withAnimation(.snappy(duration: 0.3)) { _ = store.reopen(item.id) }
    }
}

/// A task still on today's list: an empty circle and its title, over a pencil rule.
private struct OpenTaskRow: View {
    let title: String
    let compact: Bool
    let showsRule: Bool

    var body: some View {
        Group {
            if compact {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 15) {
                        SketchCheck(size: 16)
                        titleText(size: 15, weight: .regular)
                    }
                    .padding(.leading, 4)
                    .padding(.vertical, 8)
                    .frame(minHeight: 28)
                    SketchRule(opacity: showsRule ? 0.47 : 0)
                        .padding(.leading, 35)
                        .padding(.top, 5)
                }
                .frame(minHeight: 40, alignment: .top)
            } else {
                HStack(alignment: .top, spacing: 15) {
                    SketchCheck(size: 20).padding(.top, 2)
                    titleText(size: 16, weight: .medium)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 5)
                .overlay(alignment: .bottom) { SketchRule(opacity: 0.45).padding(.leading, 35) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), still open")
    }

    private func titleText(size: CGFloat, weight: Font.Weight) -> some View {
        Text(title)
            .font(Theme.text(size, weight))
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}
