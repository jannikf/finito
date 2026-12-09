import SwiftUI

/// La Stagione: the year looked back on as an opera season, in acts. Gazza with his bouquet,
/// how much was finished, the busiest day, the best month, the favourite weekday, the
/// encores and the opening night.
struct SeasonContent: View {
    let year: Int
    let metrics: CompletedMetrics
    @Environment(FinitoStore.self) private var store

    var body: some View {
        let season = store.season(year)
        let calendar = store.calendar
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(year))
                            .font(Theme.text(metrics.compact ? 15 : 17, .semibold))
                            .foregroundStyle(Theme.faded)
                        Text(season.finished.formatted())
                            .font(.system(size: metrics.compact ? 46 : 56, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                            .monospacedDigit()
                        Text(season.finished == 1 ? "task finished" : "tasks finished")
                            .font(Theme.text(metrics.compact ? 16 : 18, .medium))
                            .foregroundStyle(Theme.ink)
                    }
                    .accessibilityElement(children: .combine)
                    Spacer(minLength: 0)
                    ReferenceGazza(asset: "GazzaBouquet")
                        .frame(height: metrics.compact ? 130 : 160)
                }
                .padding(.top, 18)

                VStack(alignment: .leading, spacing: 0) {
                    if let busiest = season.busiestDay {
                        act("The big night",
                            String(localized: "\(busiest.day.formatted(.dateTime.weekday(.wide).day().month(.wide))): \(busiest.count) finished"))
                    }
                    if let best = season.bestMonth {
                        act("Best month", String(localized: "\(calendar.standaloneMonthSymbols[best.month - 1]), with \(best.count)"))
                    }
                    if let favourite = season.favouriteWeekday {
                        act("Favourite day", String(localized: "\(calendar.weekdaySymbols[favourite.weekday - 1]), with \(favourite.count)"))
                    }
                    act("Days on stage",
                        season.daysOnStage == 1 ? String(localized: "1 day with something finished") : String(localized: "\(season.daysOnStage) days with something finished"))
                    if season.clearedDays > 0 {
                        act("Curtain calls",
                            season.longestEncore >= 2
                                ? String(localized: "\(season.clearedDays) days cleared · longest encore \(season.longestEncore) days")
                                : String(localized: "\(season.clearedDays) days cleared"))
                    }
                    if let opening = season.opening {
                        act("Opening night",
                            String(localized: "“\(opening.title)”, \(opening.filedAt.formatted(.dateTime.day().month(.wide)))"), last: true)
                    }
                }
                .padding(.horizontal, metrics.compact ? 14 : 16)
                .padding(.vertical, 4)
                .notebookCard(tilted: false)
                .padding(.top, 18)

                Text(line(season))
                    .font(Theme.text(metrics.compact ? 15 : 16, .medium))
                    .italic()
                    .foregroundStyle(Theme.faded)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, 20)
            }
            .padding(.horizontal, metrics.inset)
            .padding(.bottom, 28)
        }
        .scrollIndicators(metrics.scrollIndicators)
    }

    private func act(_ title: LocalizedStringKey, _ detail: String, last: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Theme.text(13, .semibold))
                .textCase(.uppercase)
                .foregroundStyle(Theme.faded)
            Text(detail)
                .font(Theme.text(metrics.compact ? 16 : 17, .medium))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            if !last { SketchRule(opacity: 0.5) }
        }
        .accessibilityElement(children: .combine)
    }

    /// Gazza's word on the season.
    private func line(_ season: Season) -> String {
        switch season.finished {
        case 0..<50: String(localized: "A short season, but what a voice.")
        case 50..<500: String(localized: "Bravo! The house was full.")
        default: String(localized: "Standing ovation, darling. Every night.")
        }
    }
}

/// At the top of All days: a way into each year's season.
struct SeasonLinks: View {
    let open: (Int) -> Void
    @Environment(FinitoStore.self) private var store
    @AppStorage(Feature.season.key) private var seasonOn = true

    var body: some View {
        let years = store.seasonYears
        if !years.isEmpty, seasonOn {
            VStack(spacing: 0) {
                ForEach(years, id: \.self) { year in
                    Button { open(year) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "theatermasks")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                            Text("La Stagione \(String(year))")
                                .font(Theme.text(17, .semibold))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 8)
                            SketchGlyph(kind: .right, size: 12, color: Theme.faded)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Looks back on the year")
                    .accessibilityIdentifier("season\(year)")
                    if year != years.last { SketchRule(opacity: 0.5).padding(.horizontal, 14) }
                }
            }
            .notebookCard(tilted: false)
        }
    }
}
