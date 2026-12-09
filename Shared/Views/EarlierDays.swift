import SwiftUI

/// The same completed-work summary on iPhone and Mac; no container or tray metaphor.
struct CompletedOverview: View {
    let count: Int
    var compact = false
    /// Gazza and his review beside the summary. Off on the Duo's spread, where he stands on
    /// the right page and the left page's summary sits right under the title.
    var withGazza = true

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                Text(count == 0 ? "Nothing completed yet" : "Today · \(count) completed")
                    .font(Theme.text(compact ? 15 : 17, .medium))
                    .foregroundStyle(Theme.faded)
                    .accessibilityLabel(count == 0 ? "Nothing completed yet" : "\(count) completed today")
                    .accessibilityIdentifier("completedTasksSummary")
                if count == 0 {
                    Text("Your finished tasks will appear here.")
                        .font(Theme.text(14))
                        .foregroundStyle(Theme.faded)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if withGazza { CompletedGazza(count: count, compact: compact) }
        }
        .padding(.top, 0)
        .padding(.bottom, withGazza && count > 0 ? -6 : 0)
        .accessibilityElement(children: .contain)
    }
}

/// Gazza's review of the day, over his portrait.
struct CompletedGazza: View {
    let count: Int
    var compact = false
    /// The review to his left instead of above him, for less height.
    var beside = false
    /// Larger where there's room, as on the Duo's spread. His review grows less than he does.
    var scale: CGFloat = 1
    /// Off where his review is set apart from him, as under the Duo's title.
    var speaks = true

    /// What he says of the day.
    static func review(_ count: Int) -> String {
        count == 0 ? String(localized: "The reviews are not in yet.") : String(localized: "A respectable performance.")
    }

    var body: some View {
        if beside {
            HStack(alignment: .top, spacing: 2) {
                GazzaSpeech(text: count == 0 ? String(localized: "The reviews are not in yet.") : String(localized: "A respectable performance."), size: 21,
                            pointer: SpeechPointer(to: CGSize(width: 22, height: 14), bow: 6))
                    .frame(width: 130)
                    .zIndex(1)
                portrait
            }
        } else {
            stacked
        }
    }

    @ViewBuilder private var portrait: some View {
        if count > 0 {
            ReferenceGazza(asset: "GazzaBouquet").frame(height: 94)
        } else {
            ReferenceGazza(asset: "GazzaConductor").frame(height: 85)
        }
    }

    private var stacked: some View {
        VStack(spacing: 0) {
            if speaks {
                GazzaSpeech(text: Self.review(count), size: 21 * min(scale, 1.15),
                            pointer: SpeechPointer(to: CGSize(width: -10 * scale, height: 26), bow: 6))
                    // Two lines however big he is: the review's room grows only as its type does.
                    .frame(width: (compact ? 140 : 155) * min(scale, 1.15))
                    // The line reaches a little way into the portrait, toward his beak.
                    .padding(.bottom, -10 * scale)
                    .zIndex(1)
            }
            if count > 0 {
                ReferenceGazza(asset: "GazzaBouquet").frame(height: 94 * scale)
            } else {
                ReferenceGazza(asset: "GazzaConductor").frame(height: 85 * scale)
            }
        }
        .frame(width: (compact ? 140 : 155) * scale)
    }
}

/// The Completed page before anything has been finished, kept or filed: nothing else to show,
/// so Gazza waits in the middle of the page at the size he has on an empty Today.
struct CompletedEmptyState: View {
    var compact = false

    var body: some View {
        VStack(spacing: 0) {
            GazzaSpeech(text: String(localized: "The reviews are not in yet."), size: compact ? 22 : 26,
                        pointer: SpeechPointer(at: 0.38, to: CGSize(width: -44, height: 34), bow: 8))
                .frame(width: compact ? 190 : 220)
                // The line reaches a little way into the portrait, toward his beak.
                .padding(.bottom, -14)
                .zIndex(1)
            ReferenceGazza(asset: "GazzaConductor")
                .frame(height: compact ? 210 : 260)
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

/// Gazza above a past day's card, the way he stands behind Up Next: a complete drawing
/// whose legs the card hides, so there's never a cropped edge in view.
struct ArchiveSpot: View {
    var compact = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            GazzaSpeech(text: String(localized: "The reviews were excellent."), size: compact ? 21 : 24,
                        pointer: SpeechPointer(to: CGSize(width: 14, height: 30), bow: 7))
                .frame(width: 165)
                .padding(.trailing, 60)
                // The line reaches a little way into the portrait, toward his beak.
                .padding(.bottom, -12)
                .zIndex(1)
            GazzaTaskPortrait(pose: .excited)
                .frame(width: 180, height: GazzaTaskPortrait.portraitHeight)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, 14)
    }
}

extension View {
    /// Lays a past day's card over the bottom edge of Gazza's portrait above it.
    func overGazza() -> some View {
        padding(.top, -GazzaTaskPortrait.cardOverlap).zIndex(1)
    }
}
