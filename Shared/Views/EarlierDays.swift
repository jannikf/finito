import SwiftUI

// The pieces of Today's tray, shared by iPhone and Mac: the day so far on a card, the past
// week as a strip of tiles, and a link to every earlier day, grouped by month on its own page.

/// The day so far: the tray, and how many are done.
struct TodayTrayCard: View {
    let count: Int
    /// The Mac panel's slightly smaller sizes.
    var compact = false

    var body: some View {
        VStack(spacing: compact ? 16 : 18) {
            TrayIllustration(filled: count > 0)
                .frame(width: compact ? 250 : 270, height: compact ? 84 : 90)
                .animation(.spring(response: 0.4, dampingFraction: 0.6), value: count > 0)
            Text(count == 0 ? "Nothing done yet" : count == 1 ? "1 done today" : "\(count) done today")
                .font(Theme.text(compact ? 26 : 28, .heavy))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText(value: Double(count)))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("todayTraySummary")
            if count == 0 {
                Text("Finish a task and its tile lands here.")
                    .font(Theme.text(compact ? 15 : 16))
                    .foregroundStyle(Theme.faded)
                    .padding(.top, compact ? -8 : -10)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, compact ? 30 : 34)
        .padding(.bottom, compact ? 24 : 28)
        .sketchCard(radius: 18)
    }
}

/// The seven days before today, oldest on the left. A day with finished tasks shows a ticked
/// tile and opens it; an empty day is a faint outline and does nothing.
struct WeekStrip: View {
    let days: [ArchiveDay]
    let today: Date
    let calendar: Calendar
    var tileSize: CGFloat = 28
    let open: (ArchiveDay) -> Void

    private var week: [(date: Date, day: ArchiveDay?)] {
        (1...7).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            return (date, days.first { calendar.isDate($0.day, inSameDayAs: date) })
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(week, id: \.date) { entry in
                column(entry.date, entry.day)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 12)
        .sketchCard(radius: 14)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("The past week")
    }

    @ViewBuilder
    private func column(_ date: Date, _ day: ArchiveDay?) -> some View {
        let count = day?.items.count ?? 0
        let label = VStack(spacing: 6) {
            Text(date.formatted(.dateTime.weekday(.abbreviated)))
                .font(Theme.text(12, .semibold))
                .foregroundStyle(Theme.faded)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            DoneTile(done: count > 0, size: tileSize)
                .padding(.vertical, 2)
            Text(count == 0 ? "–" : "\(count)")
                .font(Theme.text(14, .bold))
                .foregroundStyle(count == 0 ? Theme.faded.opacity(0.6) : Theme.ink)
                .monospacedDigit()
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())

        let spoken = date.formatted(.dateTime.weekday(.wide).day().month(.wide))
        if let day {
            Button { open(day) } label: { label }
                .buttonStyle(DayPressStyle())
                .accessibilityLabel("\(spoken), \(count) done")
                .accessibilityIdentifier("pastDay")
        } else {
            label
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(spoken), nothing done")
        }
    }
}

/// A gentle highlight under a pressed (or hovered) day.
private struct DayPressStyle: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                if configuration.isPressed || hovering {
                    SketchShape(radius: 9).fill(Theme.highlight.opacity(configuration.isPressed ? 1 : 0.7))
                }
            }
            .onHover { hovering = $0 }
    }
}

/// "Earlier" on Today's tray: the past week, and the link to every earlier day. Stays the
/// same size however long the history grows.
struct EarlierSection: View {
    let days: [ArchiveDay]
    let today: Date
    let calendar: Calendar
    /// The Mac panel's slightly smaller sizes.
    var compact = false
    let openDay: (ArchiveDay) -> Void
    let openAllDays: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SketchSectionLabel(title: "Earlier")
            WeekStrip(days: days, today: today, calendar: calendar, tileSize: compact ? 26 : 28, open: openDay)
            Button(action: openAllDays) {
                HStack(spacing: 0) {
                    Text("All days")
                        .font(Theme.text(compact ? 15.5 : 16.5, .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 8)
                    Text("\(days.count) \(days.count == 1 ? "day" : "days") · \(days.doneCount) done")
                        .font(Theme.text(13.5))
                        .foregroundStyle(Theme.faded)
                        .monospacedDigit()
                        .padding(.trailing, 9)
                    SketchGlyph(kind: .right, size: 14)
                }
                .padding(.leading, 15)
                .padding(.trailing, 10)
                .frame(height: 50)
                .sketchCard()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("allDays")
        }
    }
}

extension [ArchiveDay] {
    /// How many tasks were finished across these days.
    var doneCount: Int { reduce(0) { $0 + $1.items.count } }
}

/// Every earlier day, newest first, under a heading for each month. One short ruled row
/// per day, so even a year of history stays easy to scan.
struct HistoryList: View {
    let days: [ArchiveDay]
    let calendar: Calendar
    var rowHeight: CGFloat = 46
    let open: (ArchiveDay) -> Void

    private struct Month: Identifiable {
        let start: Date
        let days: [ArchiveDay]
        var id: Date { start }
        var done: Int { days.doneCount }
    }

    private var months: [Month] {
        let groups = Dictionary(grouping: days) { calendar.dateInterval(of: .month, for: $0.day)?.start ?? $0.day }
        return groups
            .map { Month(start: $0.key, days: $0.value.sorted { $0.day > $1.day }) }
            .sorted { $0.start > $1.start }
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(months) { month in
                HStack(alignment: .firstTextBaseline) {
                    Text(monthTitle(month.start))
                        .font(Theme.text(14, .bold))
                        .foregroundStyle(Theme.faded)
                    Spacer()
                    Text("\(month.done) done")
                        .font(Theme.text(13))
                        .foregroundStyle(Theme.faded)
                        .monospacedDigit()
                }
                .padding(.horizontal, 2)
                .padding(.top, month.id == months.first?.id ? 0 : 26)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(Array(month.days.enumerated()), id: \.element.id) { index, day in
                        Button { open(day) } label: {
                            row(day, last: index == month.days.count - 1)
                        }
                        .buttonStyle(DayPressStyle())
                        .accessibilityIdentifier("historyDay")
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .sketchCard(radius: 14)
            }
        }
    }

    private func row(_ day: ArchiveDay, last: Bool) -> some View {
        HStack(spacing: 12) {
            Text(day.day.formatted(.dateTime.day()))
                .font(Theme.text(19, .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
                .frame(width: 28, alignment: .trailing)
            Text(day.day.formatted(.dateTime.weekday(.wide)))
                .font(Theme.text(16, .medium))
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            Text("\(day.items.count) done")
                .font(Theme.text(13.5))
                .foregroundStyle(Theme.faded)
                .monospacedDigit()
            SketchGlyph(kind: .right, size: 13)
        }
        .padding(.horizontal, 10)
        .frame(height: rowHeight)
        .overlay(alignment: .bottom) {
            if !last { SketchRule(opacity: 0.5).padding(.leading, 50).padding(.trailing, 8) }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide))), \(day.items.count) done")
    }

    private func monthTitle(_ start: Date) -> String {
        calendar.isDate(start, equalTo: Date(), toGranularity: .year)
            ? start.formatted(.dateTime.month(.wide))
            : start.formatted(.dateTime.month(.wide).year())
    }
}
