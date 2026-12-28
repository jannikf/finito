import SwiftUI

/// Choosing when a task is for: today, tomorrow, a day picked from the calendar, or someday.
/// Pencilled like the repeat choices, the choice highlighted.
struct PlanPicker: View {
    @Binding var plan: TaskPlan?
    var calendar: Calendar = .current
    var today: Date = Date()
    /// A reminder's task has a day or none: Reminders has no Someday.
    var allowsSomeday = true
    /// Every choice, next week too, whatever is on in Advanced: for a task already in Later.
    var offersAll = false
    @AppStorage(Feature.laterDays.key) private var laterDays = false
    @AppStorage(Feature.someday.key) private var someday = false
    /// The calendar is open under "On a day".
    @State private var choosingDay = false

    /// Whether there's anything to choose beyond Today (Settings → Advanced).
    static var hasChoices: Bool { Feature.laterDays.isOn || Feature.someday.isOn }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            option("Today", chosen: plan == nil && !choosingDay) { plan = nil; choosingDay = false }
            if laterDays || offersAll {
            option("Tomorrow", chosen: plan == tomorrowPlan && !choosingDay) { plan = tomorrowPlan; choosingDay = false }
            if offersNextWeek {
                option("Next Week", chosen: plan == nextWeekPlan && !choosingDay) { plan = nextWeekPlan; choosingDay = false }
            }
            option("On a day", chosen: isPickedDay || choosingDay) {
                withAnimation(.snappy(duration: 0.2)) { choosingDay.toggle() }
            } detail: {
                if isPickedDay {
                    Text(pickedDay.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                        .font(Theme.text(15, .medium))
                        .foregroundStyle(Theme.faded)
                }
            }
            if choosingDay {
                SketchCalendar(selection: pickedDay, from: tomorrow, calendar: calendar) { day in
                    plan = .on(day, calendar: calendar)
                    withAnimation(.snappy(duration: 0.2)) { choosingDay = false }
                }
                .padding(.bottom, 6)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            }
            if (someday || offersAll) && allowsSomeday { option("Someday", chosen: plan == .someday && !choosingDay) { plan = .someday } }
        }
        .animation(.snappy(duration: 0.2), value: plan)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planPicker")
    }

    private var tomorrow: Date { calendar.date(byAdding: .day, value: 1, to: today) ?? today }
    private var tomorrowPlan: TaskPlan { .on(tomorrow, calendar: calendar) }
    private var nextWeekPlan: TaskPlan { .nextWeek(calendar: calendar, today: today) }
    /// Not on a Sunday, when next week starts tomorrow.
    private var offersNextWeek: Bool { offersAll && nextWeekPlan != tomorrowPlan }
    /// A day without a choice of its own above.
    private var isPickedDay: Bool {
        if case .day = plan, plan != tomorrowPlan, !(offersNextWeek && plan == nextWeekPlan) { return true }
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
