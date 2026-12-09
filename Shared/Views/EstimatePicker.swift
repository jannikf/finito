import SwiftUI

/// About how long a task takes: a row of pencilled chips, or none.
struct EstimatePicker: View {
    @Binding var minutes: Int?

    static let choices = [5, 15, 30, 60, 90, 120, 180]

    var body: some View {
        // Wraps onto a second line on a narrow screen rather than squeezing the chips.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chips(Self.choices) }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) { chips(Array(Self.choices.prefix(4))) }
                HStack(spacing: 6) { chips(Array(Self.choices.dropFirst(4))) }
            }
        }
        .animation(.snappy(duration: 0.2), value: minutes)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("estimatePicker")
    }

    @ViewBuilder
    private func chips(_ values: [Int]) -> some View {
        ForEach(values, id: \.self) { value in
            let chosen = minutes == value
            Button { minutes = chosen ? nil : value } label: {
                Text(Estimate.short(value))
                    .font(Theme.text(15, chosen ? .bold : .medium))
                    .foregroundStyle(chosen ? Theme.ink : Theme.faded)
                    .padding(.horizontal, 9)
                    .frame(minWidth: 40, minHeight: 36)
                    .background {
                        if chosen {
                            SketchShape(radius: 9).fill(Theme.highlight)
                                .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: 0.6) }
                        }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityLabel(Estimate.spoken(value))
            .accessibilityAddTraits(chosen ? .isSelected : [])
            .accessibilityHint(chosen ? "Clears the estimate" : "")
        }
    }
}

/// How an estimate reads.
enum Estimate {
    /// "15m", "1h", "1h 30m".
    static func short(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return String(localized: "\(m)m") }
        return m == 0 ? String(localized: "\(h)h") : String(localized: "\(h)h \(m)m")
    }

    /// "15 minutes", "1 hour 30 minutes", for VoiceOver.
    static func spoken(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }

    static let defaultDayHours = 6.0
}

/// Above "Today": what the estimates add up to, and a gentle word when it's more than a
/// day holds. Nothing when no task has an estimate.
struct DayLoadNote: View {
    let minutes: Int
    let dayHours: Double

    var isOver: Bool { Double(minutes) > dayHours * 60 }

    var body: some View {
        Text(isOver ? "About \(Estimate.short(minutes)) planned · more than a day holds"
                    : "About \(Estimate.short(minutes)) planned")
            .font(Theme.text(13, isOver ? .semibold : .medium))
            .foregroundStyle(isOver ? Theme.accent : Theme.faded)
            .fixedSize()
            .accessibilityLabel(isOver
                ? Text("About \(Estimate.spoken(minutes)) planned today, more than the \(Estimate.spoken(Int(dayHours * 60))) a day holds")
                : Text("About \(Estimate.spoken(minutes)) planned today"))
    }
}
