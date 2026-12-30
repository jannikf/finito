import SwiftUI

/// Completed with nothing finished in the last seven days.
struct NothingCompletedNote: View {
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nothing completed yet")
                .font(Theme.text(compact ? 15 : 17, .medium))
                .accessibilityIdentifier("completedTasksSummary")
            Text("Your finished tasks will appear here.")
                .font(Theme.text(14))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.faded)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// The Completed page before anything has been finished, kept or filed: nothing else to show,
/// so Gazza waits in the middle of the page at the size he has on an empty Today.
struct CompletedEmptyState: View {
    var compact = false

    var body: some View {
        VStack(spacing: 0) {
            ReferenceGazza(asset: "GazzaConductor")
                .frame(height: compact ? 140 : 170)
            Text("Nothing completed yet")
                .font(Theme.text(compact ? 25 : 28, .bold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .padding(.top, 22)
                .accessibilityIdentifier("completedTasksSummary")
            Text("Your finished tasks will appear here.")
                .font(Theme.text(compact ? 16 : 18))
                .foregroundStyle(Theme.faded)
                .multilineTextAlignment(.center)
                .padding(.top, 12)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}

/// The two most recent days are plain links; the complete archive is one tap further.
struct EarlierSection: View {
    let days: [ArchiveDay]
    let today: Date
    let calendar: Calendar
    var compact = false
    let openDay: (ArchiveDay) -> Void
    let openAllDays: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Previous days")
                .font(Theme.text(compact ? 19 : 21, .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(days.prefix(2))) { day in
                Button { openDay(day) } label: {
                    HStack(spacing: 8) {
                        Text(dayTitle(day.day))
                        Spacer(minLength: 4)
                        Text("\(day.items.count) completed")
                            .foregroundStyle(Theme.faded)
                        SketchGlyph(kind: .right, size: 13)
                    }
                    .font(Theme.text(compact ? 14 : 15, .medium))
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .overlay(alignment: .bottom) { SketchRule(opacity: 0.5) }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pastDay")
            }
            Button("All days", action: openAllDays)
                .buttonStyle(.plain)
                .font(Theme.text(15, .medium))
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
                .accessibilityIdentifier("allDays")
        }
    }

    private func dayTitle(_ date: Date) -> String {
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           calendar.isDate(date, inSameDayAs: yesterday) { return String(localized: "Yesterday") }
        return date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}

struct HistoryList: View {
    let days: [ArchiveDay]
    let calendar: Calendar
    var rowHeight: CGFloat = 50
    let open: (ArchiveDay) -> Void

    private struct Month: Identifiable {
        let start: Date
        let days: [ArchiveDay]
        var id: Date { start }
    }

    private var months: [Month] {
        Dictionary(grouping: days) { calendar.dateInterval(of: .month, for: $0.day)?.start ?? $0.day }
            .map { Month(start: $0.key, days: $0.value.sorted { $0.day > $1.day }) }
            .sorted { $0.start > $1.start }
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if days.isEmpty {
                Text("No previous days yet.")
                    .font(Theme.text(17, .medium))
                    .foregroundStyle(Theme.faded)
                    .padding(.vertical, 30)
            }
            ForEach(months) { month in
                Text(month.start.formatted(.dateTime.month(.wide).year()))
                    .font(Theme.text(21, .bold))
                    .foregroundStyle(Theme.ink)
                    .padding(.top, month.id == months.first?.id ? 0 : 28)
                    .padding(.bottom, 8)
                    .accessibilityAddTraits(.isHeader)
                ForEach(month.days) { day in
                    Button { open(day) } label: {
                        HStack(spacing: 8) {
                            Text(day.day.formatted(.dateTime.weekday(.wide).day()))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(day.items.count) completed")
                                .font(Theme.text(13))
                                .foregroundStyle(Theme.faded)
                            SketchGlyph(kind: .right, size: 13)
                        }
                        .font(Theme.text(16, .medium))
                        .foregroundStyle(Theme.ink)
                        .frame(minHeight: max(44, rowHeight))
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) { SketchRule(opacity: 0.5) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide))), \(day.items.count) completed")
                    .accessibilityIdentifier("historyDay")
                }
            }
        }
    }
}
