import SwiftUI

/// The top of Today's list: the title, with the number of tasks above it once there are many.
struct TodayOverture: View {
    var openCount: Int
    var compact = false

    /// In the room above the title, so the title never moves when it appears: how many
    /// tasks there are once there are many.
    @ViewBuilder
    private var aboveTitle: some View {
        Group {
            if openCount >= 10 {
                Text("\(openCount) tasks")
                    .font(Theme.text(13, .medium))
                    .foregroundStyle(Theme.faded)
                    .fixedSize()
            }
        }
        // Hung from a zero-height strip at the title's top edge, so it always sits just
        // above "Today", never on it.
        .frame(height: 0, alignment: .bottom)
        .offset(y: 4)
        .swapVeiled()
    }

    var body: some View {
        // On the iPhone, every page's title alike; the Mac keeps its big brushed one.
        Group {
            if compact {
                NotebookTitle(title: String(localized: "Today"), size: 36, weight: .bold, brush: true)
            } else {
                NotebookTitle(title: String(localized: "Today"), size: SketchNavHeader.titleSize)
            }
        }
        .overlay(alignment: .topLeading) { aboveTitle }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Exactly where WorkbenchState puts it, so "Today" stays put as the list comes and goes.
        .padding(.top, compact ? 48 : 16 + SketchNavHeader.titleDrop)
        // Room under the pencil line for the Up Next card's tape.
        .padding(.bottom, 24)
    }
}
