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
        String(localized: "\(day.formatted(.dateTime.day().month(.wide))) · \(items.count) completed")
    }
}

/// Today's Completed page: the day so far on a card, what's finished and what's still open,
/// and earlier days underneath.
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
                    todayPart(withGazza: false)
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

    /// The day so far: the overview, what's finished and what's still open.
    private func todayPart(withGazza: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !withGazza && !store.filedToday.isEmpty {
                perchedOverview()
            } else {
                CompletedOverview(count: store.filedToday.count, compact: metrics.compact, withGazza: withGazza)
                if !withGazza { Spacer().frame(height: 22) }
            }
            if !store.filedToday.isEmpty { finished(counted: !withGazza) }
            if !store.tasks.isEmpty { stillOpen }
        }
    }

    private var column: some View {
        let compact = metrics.compact
        return ScrollView {
            if isEmpty {
                CompletedEmptyState(compact: compact)
                    .padding(.horizontal, metrics.inset)
                    // Centred on the page as a whole, not just the room under the title.
                    .padding(.bottom, compact ? 90 : 160)
                    .containerRelativeFrame(.vertical)
                    .overlay(alignment: .topLeading) { pageTitle.padding(.horizontal, metrics.inset) }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    pageTitle
                    // Under a scrolling title Gazza perches on the card just as on the open
                    // spread's left page, so opening the Duo keeps the page as it was.
                    if scrollingTitle != nil && !store.filedToday.isEmpty {
                        perchedOverview()
                    } else {
                        CompletedOverview(count: store.filedToday.count, compact: compact)
                    }
                    if !store.filedToday.isEmpty { finished(counted: scrollingTitle != nil) }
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

    /// Gazza perched on the Finished card, his review under the title to his left, so the
    /// card keeps close under the title; the day's count moves into the card. Under a
    /// scrolling title he rises up beside it, which brings the card up. The card hides his
    /// bottom, as he's drawn for. He's the same shut and opened up: the spread's left page
    /// is the shut screen, widened.
    private func perchedOverview() -> some View {
        let scale: CGFloat = scrollingTitle == nil ? 1 : 1.55
        let words = min(scale, 1.15)
        let height = 94 * scale
        // Where he stands: his right edge this far in from the card's, his top this far from
        // under the title (above it, under a scrolling title, rising up beside it).
        let trailing: CGFloat = scrollingTitle == nil ? 56 : 29
        let gazzaTop: CGFloat = scrollingTitle == nil ? 6 : -20
        let wordsTop: CGFloat = scrollingTitle == nil ? 40 : 20
        // The line runs from just past the review's words to just short of his beak (aimed a
        // little under it, at his chin), which
        // the picture has a sixteenth of the way down and a fifth of the way in.
        let lines = 2 * 21 * words * 28 / 26
        let start = wordsTop + lines * 0.45
        let beak = gazzaTop + height * 0.06
        let reach = 6 + height * 0.703 * 0.2 + 18
        return ZStack(alignment: .topLeading) {
            HStack(alignment: .top, spacing: 6) {
                GazzaSpeech(text: CompletedGazza.review(store.filedToday.count), size: 21 * words,
                            pointer: SpeechPointer(at: 1, to: CGSize(width: reach, height: beak + 25 - start),
                                                   bow: -3, beside: 0.45))
                    .frame(width: (metrics.compact ? 140 : 155) * words)
                    .padding(.top, wordsTop)
                ReferenceGazza(asset: "GazzaBouquet")
                    .frame(height: height)
                    .padding(.top, gazzaTop)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, trailing)
        }
        .padding(.bottom, -GazzaTaskPortrait.cardOverlap)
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

    /// The Finished card; `counted` puts the day's count in its top right, small, where
    /// Gazza's review has taken its place under the title.
    private func finished(counted: Bool) -> some View {
        VStack(alignment: .leading, spacing: metrics.compact ? 5 : 3) {
            AdaptiveRow(alignment: .firstTextBaseline) { stacked in
                Text("Finished")
                    .font(Theme.text(19, .bold))
                    .accessibilityAddTraits(.isHeader)
                if counted {
                    if !stacked { Spacer(minLength: 8) }
                    Text("Today · \(store.filedToday.count) completed")
                        .font(Theme.text(13, .medium))
                        .foregroundStyle(Theme.faded)
                        .accessibilityLabel("\(store.filedToday.count) completed today")
                        .accessibilityIdentifier("completedTasksSummary")
                }
            }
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
    /// A year's look back, La Stagione, from the links at the top.
    var onOpenSeason: ((Int) -> Void)? = nil
    @Environment(FinitoStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                if let onOpenSeason { SeasonLinks(open: onOpenSeason) }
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
