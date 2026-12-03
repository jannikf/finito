import SwiftUI

/// The small label above the first open task.
struct UpNextLabel: View {
    var size: CGFloat = 16.5

    var body: some View {
        Text("Up Next")
            .font(Theme.text(size, .semibold))
            .italic()
            .foregroundStyle(Theme.faded)
            .accessibilityHidden(true)
    }
}
