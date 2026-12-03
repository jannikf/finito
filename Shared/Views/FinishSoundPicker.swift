import SwiftUI

/// Choosing what plays as a finished task lands. Each choice plays as it's picked, so it
/// can be chosen by ear.
struct FinishSoundPicker: View {
    @AppStorage(SettingsKey.finishSound) private var selection = FinishSound.standard.rawValue
    var rowHeight: CGFloat = 37

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            grid(FinishSound.allCases.filter { !$0.isOperatic })
            Text("Opera")
                .font(Theme.text(13, .semibold))
                .foregroundStyle(Theme.faded)
                .padding(.leading, 4)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            grid(FinishSound.allCases.filter(\.isOperatic))
        }
        .animation(.snappy(duration: 0.2), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Sound when a task is completed")
    }

    private func grid(_ sounds: [FinishSound]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 4) {
            ForEach(sounds) { sound in
                let chosen = sound.rawValue == selection
                Button {
                    selection = sound.rawValue
                    FinitoFeedback.shared.preview(sound)
                } label: {
                    Text(sound.title)
                        .font(Theme.text(14.5, chosen ? .semibold : .medium))
                        .foregroundStyle(chosen ? Theme.ink : Theme.faded)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: rowHeight)
                        .background {
                            if chosen {
                                SketchShape(radius: 9).fill(Theme.highlight)
                                    .overlay { PencilStroke(shape: SketchShape(radius: 9), opacity: 0.8) }
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier("finishSound-\(sound.rawValue)")
            }
        }
    }
}
