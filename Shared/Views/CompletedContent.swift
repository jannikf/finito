import SwiftUI

// The Completed pages' content, the same on iPhone and Mac: the last seven days as a chart
// with earlier days below, every earlier day, and one past day. Each platform wraps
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
        String(localized: "\(day.formatted(.dateTime.day().month(.wide))) · \(items.count) completed")
    }
}

/// Today's Completed page: the last seven days on a card, and earlier days
/// underneath.
struct CompletedContent: View {
    let metrics: CompletedMetrics
    let onOpenDay: (ArchiveDay) -> Void
    let onOpenAllDays: () -> Void
    /// Where the fold is, on the Duo opened up: today on the left page, every previous day on
    /// the right, rather than one column stretched across both.
    var foldX: CGFloat? = nil
    /// The page's title, set at the top of the content so it scrolls away with it; nil where
    /// the page keeps its title in a header.
    var scrollingTitle: String? = nil
    @Environment(FinitoStore.self) private var store
    /// The empty page's heights: the page, what Gazza and his words take, and the title over them.
    @State private var emptyRoom = (page: CGSize.zero, content: CGFloat(0), title: CGFloat(0))

    private var isEmpty: Bool {
        store.filedToday.isEmpty && store.tasks.isEmpty && store.earlierDays.isEmpty
    }

    var body: some View {
        if let foldX, !isEmpty {
            spread(foldX: foldX)
        } else {
            column
        }
    }

    private func spread(foldX: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    pageTitle
                    daySoFar
                }
                    .padding(.horizontal, metrics.inset)
                    .padding(.bottom, 28)
            }
            .frame(width: foldX)
            ScrollView {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Previous days")
                        .font(Theme.text(21, .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    if store.earlierDays.isEmpty {
                        Text("Days you've finished tasks on will be listed here.")
                            .font(Theme.text(16, .medium))
                            .foregroundStyle(Theme.faded)
                    } else {
                        HistoryList(days: store.earlierDays, calendar: store.calendar, rowHeight: 50, open: onOpenDay)
                    }
                }
                .padding(.horizontal, metrics.inset)
                .padding(.top, 22)
                .padding(.bottom, 28)
            }
        }
        .scrollIndicators(metrics.scrollIndicators)
    }

    /// The day so far: the week's chart, or a word on what will be here.
    @ViewBuilder private var daySoFar: some View {
        Group {
            if hasWeek { week } else { NothingCompletedNote(compact: metrics.compact) }
        }
        .padding(.top, 14)
        if dayDone { todayList }
    }

    private var column: some View {
        let compact = metrics.compact
        return ScrollView {
            if isEmpty {
                // Centred on the page as a whole, not just the room under the title, as far as
                // it fits: on a short page (the Duo opened up) it starts under the title instead,
                // rather than rising into the header, and the page scrolls.
                let centred = (emptyRoom.page.height - (compact ? 90 : 160) - emptyRoom.content) / 2
                CompletedEmptyState(compact: compact)
                    .padding(.horizontal, metrics.inset)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { emptyRoom.content = $0 }
                    // On the Duo opened up, on the fold: the page ends at the button column, so
                    // its middle is short of the spine.
                    .offset(x: foldX.map { $0 - emptyRoom.page.width / 2 } ?? 0)
                    .padding(.top, max(centred, emptyRoom.title + 14))
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity, minHeight: emptyRoom.page.height, alignment: .top)
                    .overlay(alignment: .topLeading) {
                        pageTitle.padding(.horizontal, metrics.inset)
                            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { emptyRoom.title = $0 }
                    }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    pageTitle
                    daySoFar
                    if !store.earlierDays.isEmpty {
                        EarlierSection(days: store.earlierDays, today: store.today, calendar: store.calendar,
                                       compact: compact, openDay: onOpenDay, openAllDays: onOpenAllDays)
                            .padding(.top, compact ? 30 : 32)
                    }
                }
                .padding(.horizontal, metrics.inset)
                .padding(.bottom, 28)
            }
        }
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { emptyRoom.page = $0 }
        .scrollIndicators(metrics.scrollIndicators)
    }

    /// Where the header would have put it: 17 under the wordmark (the page's header ends
    /// there, past the fade), 6 over the content.
    @ViewBuilder private var pageTitle: some View {
        if let scrollingTitle {
            NotebookTitle(title: scrollingTitle, size: SketchNavHeader.titleSize)
                .padding(.top, SketchNavHeader.titleDrop)
                .foregroundStyle(Theme.ink)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
        }
    }

    /// The last seven days as a chart, on a card. Today's finished tasks
    /// are listed below it, in `todayList`.
    private var week: some View {
        WeekChart(days: WeekChart.days(in: store), compact: metrics.compact, calendar: store.calendar)
    }

    /// Today's list is cleared, and "All done!" there leaves its finished tasks out: they're
    /// listed here instead.
    private var dayDone: Bool { store.tasks.isEmpty && !store.filedToday.isEmpty }

    /// Today's finished tasks on a card, newest first; a tap puts one back on the list.
    private var todayList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today")
                .font(Theme.text(metrics.compact ? 18 : 21, .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            FinishedList(items: store.filedToday, metrics: metrics, tight: true)
                .padding(.horizontal, metrics.compact ? 10 : 14)
                .padding(.vertical, 6)
                .notebookCard(tilted: false)
                .accessibilityIdentifier("todayFinished")
        }
        .padding(.top, metrics.compact ? 26 : 30)
    }

    /// Anything finished in the last seven days, for the chart to show.
    private var hasWeek: Bool {
        WeekChart.days(in: store).contains { $0.count > 0 }
    }
}

/// Every earlier day, grouped by month.
struct AllDaysContent: View {
    let metrics: CompletedMetrics
    let onOpenDay: (ArchiveDay) -> Void
    /// A year's look back, La Stagione, from the links at the top.
    var onOpenSeason: ((Int) -> Void)? = nil
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                if let onOpenSeason { SeasonLinks(open: onOpenSeason) }
                HistoryList(days: store.earlierDays, calendar: store.calendar,
                            rowHeight: metrics.compact ? 40 : 50, open: onOpenDay)
            }
            .padding(.horizontal, metrics.inset)
            .padding(.top, 24)
            .padding(.bottom, metrics.compact ? 28 : 24)
        }
        .scrollIndicators(metrics.scrollIndicators)
    }
}

/// One past day's finished tasks, on a card.
struct DayContent: View {
    let day: ArchiveDay
    let metrics: CompletedMetrics
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Looked up afresh, so a task reopened here leaves the list.
                FinishedList(items: store.archiveDay(day.day)?.items ?? [], metrics: metrics)
                    .padding(.horizontal, metrics.compact ? 10 : 14)
                    .padding(.vertical, 6)
                    .notebookCard(tilted: false)
            }
            .padding(.horizontal, metrics.inset)
            .padding(.top, 20)
            .padding(.bottom, 28)
        }
        .scrollIndicators(metrics.scrollIndicators)
    }
}

/// Today's finished tasks on a card, newest first, each reopened with a tap on its check: the
/// left page of the Duo opened up. Before anything is finished, a line saying where they'll go.
struct DoneTodayList: View {
    /// Opened up, where each row is, so a finished task can be carried back across to Today;
    /// and the one being carried, shown faint where it was.
    var frames: FrameBook? = nil
    var carriedID: UUID? = nil
    @Environment(FinitoStore.self) private var store

    var body: some View {
        if store.filedToday.isEmpty {
            Text("Tick a task off and it lands here.")
                .font(Theme.text(16, .medium))
                .foregroundStyle(Theme.faded)
                .padding(.top, 4)
        } else {
            FinishedList(items: store.filedToday, metrics: .iPhone(inset: 0), tight: true, frames: frames, carriedID: carriedID)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .notebookCard(tilted: false)
        }
    }
}

/// Finished tasks, newest first, ruled like the sketch's archive rows. `items` are oldest first.
private struct FinishedList: View {
    let items: [FiledItem]
    let metrics: CompletedMetrics
    /// Today's card, where the iPhone's rows sit closer together.
    var tight = false
    var frames: FrameBook? = nil
    var carriedID: UUID? = nil
    @Environment(FinitoStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Ruled between tasks only: the card's own edge closes the last one.
            ForEach(items.reversed()) { item in
                let ruled = item.id != items.first?.id
                Group {
                    if metrics.compact {
                        ArchivedTaskRow(title: item.title, time: item.filedAt, showsRule: ruled, onReopen: { reopen(item) })
                            .padding(.leading, 5)
                            .padding(.bottom, 2)
                    } else {
                        ArchivedTaskRow(title: item.title, time: item.filedAt, showsRule: ruled,
                                        verticalPadding: tight ? 7 : 10, onReopen: { reopen(item) })
                    }
                }
                .opacity(carriedID == item.id ? 0.3 : 1)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame in
                    frames?.frames[item.id] = frame
                }
            }
        }
    }

    private func reopen(_ item: FiledItem) {
        withAnimation(.snappy(duration: 0.3)) { _ = store.reopen(item.id) }
        Announce.say(String(localized: "\(item.title) is back on today’s list"))
    }
}
