import SwiftUI

/// A month of days in the notebook's hand: the month in ink, pencil arrows to turn it, and the
/// chosen day shaded in butter. Days before `from` are faded and can't be picked.
struct SketchCalendar: View {
    let selection: Date
    let from: Date
    var calendar: Calendar = .current
    let onPick: (Date) -> Void
    /// The first day of the month on show.
    @State private var month: Date

    init(selection: Date, from: Date, calendar: Calendar = .current, onPick: @escaping (Date) -> Void) {
        self.selection = selection
        self.from = from
        self.calendar = calendar
        self.onPick = onPick
        _month = State(initialValue: calendar.dateInterval(of: .month, for: selection)?.start ?? selection)
    }

    private var firstMonth: Date { calendar.dateInterval(of: .month, for: from)?.start ?? from }
    private var canGoBack: Bool { month > firstMonth }

    /// The month's days, after blanks for the weekdays before its first.
    private var cells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let days = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: lead) + days.map(Optional.some)
    }

    private var weekdays: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(Theme.text(16, .semibold))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Spacer(minLength: 0)
                turn(.back, by: -1, label: "Previous month").disabled(!canGoBack).opacity(canGoBack ? 1 : 0.3)
                turn(.right, by: 1, label: "Next month")
            }
            .padding(.leading, 4)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(Theme.text(12, .semibold))
                        .foregroundStyle(Theme.faded)
                        .frame(height: 20)
                        .accessibilityHidden(true)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day { dayButton(day) } else { Color.clear.frame(height: 34) }
                }
            }
        }
        .padding(10)
        .sketchCard(radius: 12, fill: Theme.paper, strength: 0.5)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planDay")
    }

    private func turn(_ kind: SketchGlyphKind, by months: Int, label: LocalizedStringKey) -> some View {
        Button {
            guard let next = calendar.date(byAdding: .month, value: months, to: month) else { return }
            withAnimation(.snappy(duration: 0.2)) { month = next }
        } label: {
            SketchGlyph(kind: kind, size: 14, color: Theme.ink)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func dayButton(_ day: Date) -> some View {
        let chosen = calendar.isDate(day, inSameDayAs: selection)
        let open = day >= calendar.startOfDay(for: from)
        return Button { onPick(day) } label: {
            Text(calendar.component(.day, from: day).formatted())
                .font(Theme.text(15, chosen ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(open ? Theme.ink : Theme.faded.opacity(0.45))
                .frame(width: 32, height: 32)
                .background {
                    if chosen { Pigment(shape: SketchShape(radius: 16), color: Theme.butter) }
                }
                .frame(maxWidth: .infinity, minHeight: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!open)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
