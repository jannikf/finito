import SwiftUI

struct WorkbenchState: View {
    let cleared: Bool
    let completedCount: Int
    let reaction: GazzaReaction
    var compact = false
    /// False where Gazza has a page of his own (the Duo opened up).
    var withGazza = true
    /// Days in a row with the list cleared, today's included.
    var encores = 0
    /// Today, for the card shared from "All done!".
    var day = Date()
    /// Today's finished tasks, newest first, listed under "All done!": a tap brings one back.
    var done: [FiledItem] = []
    var bringBack: (FiledItem) -> Void = { _ in }
    let openCompleted: () -> Void
    @AppStorage(Feature.encores.key) private var encoresOn = true
    @AppStorage(Feature.dayCard.key) private var dayCardOn = true

    private var completedSummary: String {
        completedCount == 1 ? String(localized: "1 task completed today") : String(localized: "\(completedCount) tasks completed today")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 8) {
                    Group {
                        if compact {
                            NotebookTitle(title: String(localized: "Today"), size: 36, weight: .bold, brush: true)
                        } else {
                            NotebookTitle(title: String(localized: "Today"), size: SketchNavHeader.titleSize)
                        }
                    }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Exactly where TodayOverture puts it (14 + 34 compact, else 16 plus the
                        // drop), so "Today" stays put when the first task arrives or the last goes.
                        .padding(.top, compact ? 24 : 16 + SketchNavHeader.titleDrop - 34)
                    if withGazza {
                        GazzaSpeech(text: reaction.line, size: compact ? 22 : 26,
                                    pointer: SpeechPointer(at: 0.35, to: CGSize(width: -14, height: 30), bow: 7))
                            .frame(width: compact ? 140 : 160)
                            // Down beside "Today", nearer Gazza, so the line can reach his beak
                            // without the words moving the title.
                            .offset(y: 44)
                            .swapVeiled()
                    }
                }
                .padding(.top, compact ? 24 : 34)
                VStack(spacing: 0) {
                    if withGazza {
                        ReferenceGazza(asset: cleared ? "GazzaCleared" : "GazzaEmptyTrousers")
                            .frame(height: compact ? 210 : 260)
                            .padding(.top, 14)
                    }
                    Text(cleared ? "All done!" : "A clear workbench.")
                        .font(Theme.text(cleared ? (compact ? 34 : 40) : (compact ? 25 : 28), .bold))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.top, 22)
                        .accessibilityIdentifier("workbenchStatus")
                    if cleared { NotebookUnderline(width: 145).padding(.top, 4) }
                    Text(cleared ? completedSummary : String(localized: "Tap + to add your first task."))
                        .font(Theme.text(compact ? 16 : 18))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)
                    if cleared, encores >= 2, encoresOn {
                        EncoreNote(count: encores)
                            .padding(.top, 10)
                    }
                    if cleared {
                        Button("View completed", action: openCompleted)
                            .buttonStyle(.plain)
                            .font(Theme.text(18, .medium))
                            .foregroundStyle(Theme.accent)
                            .underline()
                            .padding(.top, 18)
                        if dayCardOn {
                            ShareDayButton(day: day, finished: completedCount, encores: encoresOn ? encores : 0)
                                .padding(.top, 14)
                        }
                    }
                }
                .swapVeiled()
                if cleared, !done.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(done) { item in
                            DoneToday.Row(item: item, compact: compact, ruled: item.id != done.last?.id) { bringBack(item) }
                        }
                    }
                    .padding(.top, 12)
                    // Where the list's rows sit, so a task brought back starts from its spot.
                    .padding(.horizontal, compact ? -8 : 0)
                }
            }
            .padding(.horizontal, compact ? 28 : 23)
            .padding(.bottom, 100)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}

/// Under "All done!": the days in a row the list has been cleared, as encores.
struct EncoreNote: View {
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "star.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.butter)
            Text("Encore! \(count) days in a row")
                .font(Theme.text(16, .semibold))
                .foregroundStyle(Theme.accent)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 32)
        .sketchCard(radius: 16, strength: 0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Encore: \(count) days in a row with the list cleared"))
        .accessibilityIdentifier("encores")
    }
}
