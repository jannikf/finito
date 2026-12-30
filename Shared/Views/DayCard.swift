import SwiftUI

/// The card shared when the day's list is done: Gazza taking his bow, the date, how many
/// tasks were finished and the encores. No task titles: what's on the list stays private.
struct DayCard: View {
    let day: Date
    let finished: Int
    var encores = 0

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(spacing: 0) {
            Image(decorative: "FinitoWordmark")
                .resizable()
                .scaledToFit()
                .frame(height: 40)
                .padding(.top, 26)
            ReferenceGazza(asset: "GazzaCleared")
                .frame(height: 190)
                .padding(.top, 12)
            Text("All done!")
                .font(Theme.text(34, .bold))
                .foregroundStyle(Theme.ink)
                .padding(.top, 10)
            NotebookUnderline(width: 120)
                .padding(.top, 2)
            Text(finished == 1 ? "1 task finished" : "\(finished) tasks finished")
                .font(Theme.text(18, .medium))
                .foregroundStyle(Theme.ink)
                .padding(.top, 10)
            Text(encores >= 2 ? String(localized: "\(day.formatted(.dateTime.weekday(.wide).day().month(.wide))) · Encore! \(encores) days in a row")
                              : day.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                .font(Theme.text(14, .medium))
                .foregroundStyle(encores >= 2 ? Theme.accent : Theme.faded)
                .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background { SketchPaper() }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .environment(\.colorScheme, .light)
    }

    /// The card as a picture, at three times its size.
    @MainActor
    static func image(day: Date, finished: Int, encores: Int) -> Image? {
        let renderer = ImageRenderer(content: DayCard(day: day, finished: finished, encores: encores))
        renderer.scale = 3
        renderer.isOpaque = false
        guard let cg = renderer.cgImage else { return nil }
        return Image(decorative: cg, scale: 3)
    }
}

/// "Share the day", under "All done!": the day's card, drawn once the button appears.
struct ShareDayButton: View {
    let day: Date
    let finished: Int
    let encores: Int
    @State private var card: Image?

    var body: some View {
        Group {
            if let card {
                ShareLink(item: card, subject: Text("All done!"),
                          preview: SharePreview(Text("All done today"), image: card)) {
                    // Small and quiet: a pencil-outlined word under the day's line, not a
                    // big button, with the tap room of one.
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Share the day")
                            .font(Theme.text(15, .medium))
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .sketchCard(radius: 11, fill: .clear, strength: 0.55)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shares a card saying the day’s list is done, without the tasks")
                .accessibilityIdentifier("shareDay")
            } else {
                // Holds the button's place while the card is drawn, so nothing moves.
                Color.clear.frame(width: 1, height: 44)
                    .accessibilityHidden(true)
            }
        }
        .task(id: "\(finished)-\(encores)") {
            card = DayCard.image(day: day, finished: finished, encores: encores)
        }
    }
}
