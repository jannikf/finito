import SwiftUI

/// Choosing how a task repeats: not at all, every day, every weekday, every week on a chosen
/// day, or every month on a chosen date. A pencilled list, the choice highlighted; picking
/// a day or date picks its line too.
struct RepeatPicker: View {
    @Binding var rule: RepeatRule?
    var calendar: Calendar = .current
    /// For "every week" and "every month" before a day is picked: today's.
    var today: Date = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            option("Don’t repeat", chosen: rule == nil) { rule = nil }
            option("Every day", chosen: rule == .daily) { rule = .daily }
            option("Every weekday", chosen: rule == .weekdays) { rule = .weekdays }
            option("Every week", chosen: isWeekly) { rule = .weekly(weekday: weekday) } detail: {
                weekdays
            }
            option("Every month", chosen: isMonthly) { rule = .monthly(day: monthDay) } detail: {
                monthDays
            }
        }
        .animation(.snappy(duration: 0.2), value: rule)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("repeatPicker")
    }

    private var isWeekly: Bool { if case .weekly = rule { true } else { false } }
    private var isMonthly: Bool { if case .monthly = rule { true } else { false } }
    private var weekday: Int {
        if case .weekly(let d) = rule { return d }
        return calendar.component(.weekday, from: today)
    }
    private var monthDay: Int {
        if case .monthly(let d) = rule { return d }
        return calendar.component(.day, from: today)
    }

    private func option(_ title: LocalizedStringKey, chosen: Bool, action: @escaping () -> Void) -> some View {
        option(title, chosen: chosen, action: action) { EmptyView() }
    }

    private func option<Detail: View>(_ title: LocalizedStringKey, chosen: Bool, action: @escaping () -> Void,
                                      @ViewBuilder detail: () -> Detail) -> some View {
        VStack(alignment: .leading, spacing: 8) {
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
                .padding(.leading, 32)
                .padding(.bottom, 6)
        }
    }

    /// The days of the week, starting where the calendar starts its week.
    private var weekdays: some View {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
        return HStack(spacing: 4) {
            ForEach(order, id: \.self) { day in
                let chosen = isWeekly && weekday == day
                Button { rule = .weekly(weekday: day) } label: {
                    Text(symbols[day - 1])
                        .font(Theme.text(15, chosen ? .bold : .medium))
                        .foregroundStyle(chosen ? Theme.ink : Theme.faded)
                        .frame(width: 34, height: 32)
                        .background {
                            if chosen {
                                SketchShape(radius: 9).fill(Theme.highlight)
                                    .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: 0.6) }
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(calendar.standaloneWeekdaySymbols[day - 1])
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }

    /// "On the 5th": a menu of dates. In shorter months a late date falls on the last day.
    private var monthDays: some View {
        Menu {
            ForEach(1...31, id: \.self) { day in
                Button(Self.ordinal(day)) { rule = .monthly(day: day) }
            }
        } label: {
            HStack(spacing: 6) {
                Text("On the \(Self.ordinal(monthDay))")
                    .font(Theme.text(15, .medium))
                    .foregroundStyle(isMonthly ? Theme.ink : Theme.faded)
                SketchGlyph(kind: .right, size: 11, color: Theme.faded).rotationEffect(.degrees(90))
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .sketchCard(radius: 9, strength: 0.5)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .fixedSize()
    }

    static func ordinal(_ day: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: day as NSNumber) ?? "\(day)"
    }
}

extension RepeatRule {
    /// "Every week on Monday", for the delete question and VoiceOver.
    func summary(calendar: Calendar = .current) -> String {
        switch self {
        case .daily: String(localized: "every day")
        case .weekdays: String(localized: "every weekday")
        case .weekly(let d): String(localized: "every \(calendar.standaloneWeekdaySymbols[d - 1])")
        case .monthly(let d): String(localized: "every month on the \(RepeatPicker.ordinal(d))")
        }
    }
}

extension View {
    /// After a repeating task is deleted: whether its repeat should stop too, or only today's
    /// copy go. The copy is already in the bin either way, with its Undo slip.
    func askStopRepeating(_ recurrence: Binding<Recurrence?>, store: FinitoStore) -> some View {
        confirmationDialog(
            recurrence.wrappedValue.map { String(localized: "“\($0.title)” repeats \($0.rule.summary()).") } ?? "",
            isPresented: Binding(get: { recurrence.wrappedValue != nil }, set: { if !$0 { recurrence.wrappedValue = nil } }),
            titleVisibility: .visible,
            presenting: recurrence.wrappedValue
        ) { r in
            Button("Stop repeating", role: .destructive) { store.stopRepeating(r.id) }
            Button("Keep repeating") {}
        } message: { _ in
            Text("Today’s is deleted. Keep it coming back, or stop it?")
        }
    }
}
