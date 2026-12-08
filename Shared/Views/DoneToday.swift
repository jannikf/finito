import SwiftUI

/// Today's finished tasks at the foot of Today, the size of the tasks above, struck through,
/// the latest first.
/// A tap on one brings it back onto the list.
enum DoneToday {
    /// Newest first: a task just finished lands at the top of Done, right under the list.
    @MainActor static func items(_ store: FinitoStore) -> [FiledItem] { store.filedToday.reversed() }

    /// A finished task. Tapped, it goes back on the list.
    struct Row: View {
        let item: FiledItem
        var compact = false
        /// A pencil rule under it, where the list doesn't draw its own lines.
        var ruled = false
        let bringBack: () -> Void
        @State private var hovering = false

        var body: some View {
            Button(action: bringBack) {
                HStack(alignment: .center, spacing: 0) {
                    SketchCheck(size: 22, done: true)
                        .frame(width: 44)
                        .padding(.leading, RowMetrics.checkCentre - 22)
                    Text(item.title)
                        .font(Theme.text(TaskTitleStyle.size(isFirst: false), .medium))
                        .foregroundStyle(Theme.faded)
                        .strikethrough(true, color: Theme.faded.opacity(0.8))
                        .lineLimit(2)
                        .padding(.leading, 4)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 45)
                .contentShape(Rectangle())
                .opacity(hovering ? 1 : 0.85)
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottom) {
                if ruled {
                    SketchRule(opacity: 0.61)
                        .padding(.leading, RowMetrics.checkCentre + (compact ? 14 : 20))
                        .offset(y: compact ? 1 : -0.5)
                        .allowsHitTesting(false)
                }
            }
            .onHover { hovering = $0 }
            #if os(macOS)
            .help("Put back on today’s list")
            #endif
            .accessibilityLabel("\(item.title), done")
            .accessibilityHint("Puts it back on today’s list")
            .accessibilityIdentifier("done-\(item.title)")
        }
    }
}
