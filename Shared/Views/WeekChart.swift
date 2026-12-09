import SwiftUI

/// The last seven days at a glance, on the Completed page: how many tasks were finished on
/// each, today on the right, as coloured-pencil bars. Today's own tasks are on Today itself.
struct WeekChart: View {
    struct Day: Identifiable {
        let day: Date
        let count: Int
        var id: Date { day }
    }

    let days: [Day]
    var compact = false
    let calendar: Calendar

    /// The seven days ending today, oldest first, from today's finished tasks and the archive.
    @MainActor static func days(in store: FinitoStore) -> [Day] {
        let calendar = store.calendar
        let today = calendar.startOfDay(for: store.today)
        let earlier = Dictionary(store.earlierDays.map { (calendar.startOfDay(for: $0.day), $0.items.count) },
                                 uniquingKeysWith: +)
        return (0..<7).reversed().compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            return Day(day: day, count: back == 0 ? store.filedToday.count : earlier[day] ?? 0)
        }
    }

    private var total: Int { days.reduce(0) { $0 + $1.count } }
    private var most: Int { max(1, days.map(\.count).max() ?? 1) }
    private var barRoom: CGFloat { compact ? 70 : 96 }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 12 : 16) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(total.formatted())
                    .font(.system(size: compact ? 30 : 36, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                Text("finished this week")
                    .font(Theme.text(compact ? 14 : 16, .medium))
                    .foregroundStyle(Theme.faded)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("weekSummary")
            HStack(alignment: .bottom, spacing: compact ? 8 : 10) {
                ForEach(days) { day in bar(day) }
            }
        }
        .padding(.horizontal, compact ? 14 : 16)
        .padding(.top, compact ? 14 : 16)
        .padding(.bottom, compact ? 12 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .notebookCard(tilted: false)
    }

    private func bar(_ day: Day) -> some View {
        let isToday = day.id == days.last?.id
        let height = day.count == 0 ? 3 : max(8, barRoom * CGFloat(day.count) / CGFloat(most))
        let shape = SketchShape(radius: day.count == 0 ? 1.5 : 6)
        return VStack(spacing: 6) {
            Text(day.count > 0 ? day.count.formatted() : " ")
                .font(Theme.text(compact ? 11 : 12, .semibold))
                .foregroundStyle(isToday ? Theme.ink : Theme.faded)
                .monospacedDigit()
            Group {
                if day.count == 0 {
                    shape.fill(Theme.rule)
                } else {
                    Pigment(shape: shape, color: Theme.butter)
                        .opacity(isToday ? 1 : 0.55)
                }
            }
            .frame(height: height)
            Text(day.day.formatted(.dateTime.weekday(.narrow)))
                .font(Theme.text(compact ? 11 : 12, isToday ? .bold : .medium))
                .foregroundStyle(isToday ? Theme.ink : Theme.faded)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(isToday ? String(localized: "Today") : day.day.formatted(.dateTime.weekday(.wide))), \(day.count) finished"))
    }
}
