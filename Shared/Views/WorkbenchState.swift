import SwiftUI

struct WorkbenchState: View {
    let cleared: Bool
    let completedCount: Int
    let reaction: GazzaReaction
    var compact = false
    /// False where Gazza takes his bow on the page across the fold (the Duo opened up).
    var withGazza = true
    /// Days in a row with the list cleared, today's included.
    var encores = 0
    /// Today, for the card shared from "All done!".
    var day = Date()
    @AppStorage(Feature.encores.key) private var encoresOn = true
    @AppStorage(Feature.dayCard.key) private var dayCardOn = true

    /// One quiet line under "All done!": "5 tasks today · 3 days in a row". The days in a row
    /// show from the second. The finished tasks themselves are behind the Completed icon.
    private var summary: String {
        let tasks = completedCount == 1 ? String(localized: "1 task today") : String(localized: "\(completedCount) tasks today")
        guard encores >= 2, encoresOn else { return tasks }
        return tasks + " · " + String(localized: "\(encores) days in a row")
    }

    var body: some View {
        ScrollView { page }
            .scrollIndicators(.hidden)
    }

    /// The page itself, without its scroll view (which tests can't draw to an image).
    var page: some View {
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
                    // Exactly where TodayOverture puts it (48 compact, else 16 plus the drop), so "Today" stays put when the first task arrives or the last goes.
                    .padding(.top, compact ? 24 : 16 + SketchNavHeader.titleDrop - 34)
                // He speaks only once the list is done.
                if withGazza && cleared {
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
                        // A little smaller when cleared, so "All done!" has room to breathe
                        // and the page fits a small iPhone without scrolling.
                        .frame(height: cleared ? (compact ? 210 : 236) : (compact ? 140 : 170))
                        .padding(.top, cleared ? 14 : 48)
                }
                Text(cleared ? "All done!" : "A clear workbench.")
                    .font(Theme.text(cleared ? (compact ? 34 : 40) : (compact ? 25 : 28), .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, cleared ? 28 : 22)
                    .accessibilityIdentifier("workbenchStatus")
                if cleared {
                    NotebookUnderline(width: 145).padding(.top, 4)
                    Text(summary)
                        .font(Theme.text(compact ? 15 : 16, .medium))
                        .foregroundStyle(Theme.faded)
                        .multilineTextAlignment(.center)
                        .padding(.top, 18)
                        .accessibilityIdentifier("clearedSummary")
                    if dayCardOn {
                        ShareDayButton(day: day, finished: completedCount, encores: encoresOn ? encores : 0)
                            .padding(.top, 20)
                    }
                } else {
                    Text("Tap + to add your first task.")
                        .font(Theme.text(compact ? 16 : 18))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.top, 16)
                }
            }
            .swapVeiled()
        }
        .padding(.horizontal, compact ? 28 : 23)
        .padding(.bottom, 100)
        .frame(maxWidth: .infinity)
    }
}
