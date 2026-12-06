import SwiftUI

/// The round tick-off target. Finished, it fills with Limone and gets a pencilled tick.
struct SketchCheck: View {
    var size: CGFloat = 20
    var done = false
    var highlighted = false
    var lineWidth: CGFloat? = nil

    var body: some View {
        ZStack {
            if done { Circle().fill(Theme.butter) }
            PencilStroke(shape: Circle(), color: highlighted ? Theme.accent : Theme.ink, opacity: 1,
                         width: lineWidth ?? (done ? 1.4 : 1.6))
            if done {
                SketchGlyph(kind: .check, size: size * 0.66, color: Color(red: 0.165, green: 0.114, blue: 0.09))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Buttons

/// The sketches' buttons: Pomodoro pigment for the main action, pale paper with a pencil
/// outline for the others.
struct SketchButtonStyle: ButtonStyle {
    var primary = true
    var height: CGFloat = 46
    var fontSize: CGFloat = 16.5

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.text(fontSize, .semibold))
            .foregroundStyle(primary ? Color(red: 1, green: 0.98, blue: 0.945) : Theme.ink)
            // One line at normal sizes; at the largest text sizes a second line, then shrinking.
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.center)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.horizontal, 10)
            .background {
                if primary {
                    Pigment(shape: SketchShape(radius: 14))
                } else {
                    SketchShape(radius: 13).fill(Theme.slip)
                        .overlay { PencilStroke(shape: SketchShape(radius: 13)) }
                }
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

// MARK: - Toggle

/// A pigment toggle: a red track when on, a pale sand track when off.
struct SketchToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Pigment(shape: SketchShape(radius: 12), color: configuration.isOn ? Theme.pomodoro : Theme.toggleOff)
                    .overlay { PencilStroke(shape: SketchShape(radius: 12), opacity: 0.64) }
                Circle().fill(Theme.slip)
                    .overlay { PencilStroke(shape: Circle(), opacity: 1, width: 0.85) }
                    .frame(width: 19, height: 19)
                    .padding(3)
            }
            .frame(width: 46, height: 25)
            .animation(.snappy(duration: 0.2), value: configuration.isOn)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

// MARK: - Slider

/// A pencilled slider: a fine rule, filled red up to a Limone knob.
struct SketchSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0.05

    var body: some View {
        GeometryReader { g in
            let span = range.upperBound - range.lowerBound
            let progress = CGFloat((value - range.lowerBound) / span)
            let x = 7 + (g.size.width - 14) * progress
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.rule).frame(height: 3)
                Capsule().fill(Theme.pomodoro).frame(width: max(0, x), height: 3)
                Circle().fill(Theme.butter)
                    .overlay { PencilStroke(shape: Circle(), opacity: 1, width: 1.1) }
                    .frame(width: 14, height: 14)
                    .offset(x: x - 7)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let p = min(max((drag.location.x - 7) / max(1, g.size.width - 14), 0), 1)
                let raw = range.lowerBound + Double(p) * span
                value = min(max((raw / step).rounded() * step, range.lowerBound), range.upperBound)
            })
        }
        .frame(height: 20)
        .accessibilityElement()
        .accessibilityValue(Text(value, format: .number.precision(.fractionLength(0...2))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + step, range.upperBound)
            case .decrement: value = max(value - step, range.lowerBound)
            @unknown default: break
            }
        }
    }
}

// MARK: - Page header
