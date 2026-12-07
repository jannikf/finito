import SwiftUI

/// Choosing when a task is for: today, tomorrow, a day picked from the calendar, or someday.
/// Pencilled like the repeat choices, the choice highlighted.
struct PlanPicker: View {
    @Binding var plan: TaskPlan?
    var calendar: Calendar = .current
    var today: Date = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            option("Today", chosen: plan == nil) { plan = nil }
            option("Tomorrow", chosen: plan == tomorrowPlan) { plan = tomorrowPlan }
            option("On a day", chosen: isPickedDay) { plan = .on(pickedDay, calendar: calendar) } detail: {
                DatePicker("Day", selection: Binding(get: { pickedDay },
                                                     set: { plan = .on($0, calendar: calendar) }),
                           in: tomorrow..., displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(Theme.accent)
                    .accessibilityIdentifier("planDay")
            }
            option("Someday", chosen: plan == .someday) { plan = .someday }
        }
        .animation(.snappy(duration: 0.2), value: plan)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planPicker")
    }

    private var tomorrow: Date { calendar.date(byAdding: .day, value: 1, to: today) ?? today }
    private var tomorrowPlan: TaskPlan { .on(tomorrow, calendar: calendar) }
    /// A day other than tomorrow.
    private var isPickedDay: Bool {
        if case .day = plan, plan != tomorrowPlan { return true }
        return false
    }
    /// The day planned, or a week from today to start from.
    private var pickedDay: Date {
        plan?.date(calendar: calendar) ?? calendar.date(byAdding: .day, value: 7, to: today) ?? today
    }

    private func option(_ title: LocalizedStringKey, chosen: Bool, action: @escaping () -> Void) -> some View {
        option(title, chosen: chosen, action: action) { EmptyView() }
    }

    private func option<Detail: View>(_ title: LocalizedStringKey, chosen: Bool, action: @escaping () -> Void,
                                      @ViewBuilder detail: () -> Detail) -> some View {
        HStack(spacing: 12) {
            Button(action: action) {
                HStack(spacing: 12) {
                    ZStack {
                        PencilStroke(shape: Circle(), opacity: 0.8)
                        if chosen { Circle().fill(Theme.ink).padding(5) }
                    }
                    .frame(width: 20, height: 20)
                    Text(title)
                        .font(Theme.text(17, chosen ? .semibold : .medium))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(chosen ? .isSelected : [])
            detail()
        }
    }
}

extension TaskPlan {
    /// "Tomorrow", "Friday", "12 Dec", or "Someday".
    func label(calendar: Calendar = .current, today: Date) -> String {
        guard let day = date(calendar: calendar) else { return String(localized: "Someday") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: day).day ?? 0
        switch days {
        case ...0: return String(localized: "Today")
        case 1: return String(localized: "Tomorrow")
        case 2...6: return day.formatted(.dateTime.weekday(.wide))
        default:
            let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: today)
            return sameYear ? day.formatted(.dateTime.day().month(.abbreviated))
                : day.formatted(.dateTime.day().month(.abbreviated).year())
        }
    }

    /// The start of next week, as the calendar starts its weeks.
    static func nextWeek(calendar: Calendar, today: Date) -> TaskPlan {
        let start = calendar.nextDate(after: today, matching: DateComponents(weekday: calendar.firstWeekday),
                                      matchingPolicy: .nextTime) ?? today.addingTimeInterval(7 * 86_400)
        return .on(start, calendar: calendar)
    }
}
