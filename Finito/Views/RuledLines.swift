import SwiftUI

/// Where each task row ends, on screen. Only `RuledLines` reads it, so scrolling redraws
/// the lines and nothing else. Entries stay when a row goes: only listed tasks get a line,
/// and a row brought back by Undo reports again (clearing on disappear raced that report).
@MainActor @Observable
final class RuleBook {
    var bottoms: [UUID: CGFloat] = [:]
}

/// The pencil rules under the tasks, placed by height alone.
struct RuledLines: View {
    let book: RuleBook
    let ids: [UUID]
    let leading: CGFloat
    let trailing: CGFloat

    var body: some View {
        GeometryReader { geo in
            let width = max(0, geo.size.width - leading - trailing)
            let top = geo.frame(in: .global).minY
            ForEach(ids, id: \.self) { id in
                if let bottom = book.bottoms[id] {
                    SketchRule(opacity: 0.61)
                        .frame(width: width)
                        .position(x: leading + width / 2, y: bottom - top - 0.5)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
