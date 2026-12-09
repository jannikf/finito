import SwiftUI

/// A few pencilled choices side by side, the chosen one highlighted: Settings' appearance
/// picker on both platforms, and the Mac panel's side.
struct PencilChoice: View {
    struct Option: Identifiable {
        let value: String
        let title: Text
        var id: String { value }
    }

    let options: [Option]
    @Binding var selection: String
    var height: CGFloat = 32
    /// A fixed width per choice, or nil to share the row.
    var optionWidth: CGFloat? = nil
    var outline: Double = 0.6
    /// Each choice is "<prefix>-<value>" for UI tests.
    var identifierPrefix: String? = nil
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // At the accessibility text sizes, shared-row choices go one under the other, so a
        // word like "System" isn't cut.
        let stacked = optionWidth == nil && textSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: optionWidth == nil ? 6 : 4))
        layout {
            ForEach(options) { option in
                let chosen = selection == option.value
                Button { selection = option.value } label: {
                    option.title
                        .font(Theme.text(15, chosen ? .semibold : .medium))
                        .foregroundStyle(chosen ? Theme.ink : Theme.faded)
                        .frame(maxWidth: optionWidth ?? .infinity, minHeight: height)
                        .frame(width: optionWidth)
                        .background {
                            if chosen {
                                SketchShape(radius: 9).fill(Theme.highlight)
                                    .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: outline) }
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier(identifierPrefix.map { "\($0)-\(option.value)" } ?? "")
            }
        }
        .animation(.snappy(duration: 0.2), value: selection)
    }
}

extension PencilChoice {
    /// System, Light or Dark.
    static func appearance(_ selection: Binding<String>, height: CGFloat, outline: Double) -> some View {
        PencilChoice(options: AppAppearance.allCases.map { Option(value: $0.rawValue, title: Text($0.title)) },
                     selection: selection, height: height, outline: outline, identifierPrefix: "appearance")
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Appearance")
            .accessibilityIdentifier("appearancePicker")
    }
}
