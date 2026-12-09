import SwiftUI

/// Choosing what plays as a finished task lands. Each choice plays as it's picked, so it
/// can be chosen by ear.
struct FinishSoundPicker: View {
    @AppStorage(SettingsKey.finishSound) private var selection = FinishSound.standard.rawValue
    var rowHeight: CGFloat = 37
    @Environment(\.dynamicTypeSize) private var textSize
    /// Four across, fewer at the accessibility text sizes so the names stay whole.
    private var columns: Int {
        textSize >= .accessibility3 ? 1 : textSize.isAccessibilitySize ? 2 : 4
    }
    /// A choice saved before its sound was removed shows as the one that now plays.
    private var current: FinishSound { FinishSound(rawValue: selection) ?? .standard }

    var body: some View {
        grid(FinishSound.allCases)
            .animation(.snappy(duration: 0.2), value: selection)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Sound when all tasks are completed")
    }

    private func grid(_ sounds: [FinishSound]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 4) {
            ForEach(sounds) { sound in
                let chosen = sound == current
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
