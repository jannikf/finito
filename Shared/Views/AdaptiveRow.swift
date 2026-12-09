import SwiftUI

/// A title and its value side by side, or one above the other at the accessibility text
/// sizes, where side by side would break words in the middle. The content is told which, so
/// it can leave out a spacer that only belongs in a row.
struct AdaptiveRow<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat? = nil
    @ViewBuilder var content: (_ stacked: Bool) -> Content
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let stacked = textSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content(stacked) }
    }
}

/// A named VoiceOver action, for the rotor of a row whose gestures (swipe, drag) VoiceOver
/// can't make.
struct RowAction: Identifiable {
    let name: String
    let perform: () -> Void
    var id: String { name }
}

extension View {
    /// Offers each action in VoiceOver's Actions rotor.
    func rowActions(_ actions: [RowAction]) -> some View {
        accessibilityActions {
            ForEach(actions) { action in
                Button(action.name, action: action.perform)
            }
        }
    }
}

/// Says something to VoiceOver: what just happened to a task that has left the screen.
@MainActor
enum Announce {
    static func say(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }
}

extension RowAction {
    /// Reordering for VoiceOver, which can't drag: to Up Next, up and down, each said aloud.
    /// `move` takes the list offset to move the task to, as `FinitoStore.move` does.
    @MainActor
    static func moves(title: String, at index: Int, of count: Int,
                      toTop: @escaping () -> Void, move: @escaping (Int) -> Void) -> [RowAction] {
        let upNext = String(localized: "\(title) is up next")
        var actions: [RowAction] = []
        if index > 1 {
            actions.append(RowAction(name: String(localized: "Move to Up Next")) {
                toTop()
                Announce.say(upNext)
            })
        }
        if index > 0 {
            actions.append(RowAction(name: String(localized: "Move up")) {
                move(index - 1)
                Announce.say(index == 1 ? upNext : String(localized: "Moved up, \(index) of \(count)"))
            })
        }
        if index < count - 1 {
            actions.append(RowAction(name: String(localized: "Move down")) {
                move(index + 2)
                Announce.say(String(localized: "Moved down, \(index + 2) of \(count)"))
            })
        }
        return actions
    }
}
