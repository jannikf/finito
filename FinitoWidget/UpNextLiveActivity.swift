#if os(iOS)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Up Next on the Lock Screen and in the Dynamic Island, with a button to finish it.
struct UpNextLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: UpNextAttributes.self) { context in
            UpNextLockScreen(state: context.state)
                .activityBackgroundTint(Theme.paper)
                .activitySystemActionForegroundColor(Theme.ink)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    FinishButton(state: state, size: 34)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.taskID == nil ? "Finito" : "Up Next")
                            .font(.system(size: 12, weight: .semibold))
                            .textCase(.uppercase)
                            .foregroundStyle(Theme.pomodoro)
                        Text(state.title)
                            .font(.system(size: 16, weight: .semibold))
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if state.remaining > 0 {
                        Text(MoreAfter.text(state.remaining))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, 46)
                    }
                }
            } compactLeading: {
                Image(systemName: state.taskID == nil ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(Theme.pomodoro)
            } compactTrailing: {
                Text(state.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .frame(maxWidth: 72)
            } minimal: {
                Image(systemName: state.taskID == nil ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(Theme.pomodoro)
            }
            .keylineTint(Theme.pomodoro)
        }
    }
}

private struct UpNextLockScreen: View {
    let state: UpNextAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            FinishButton(state: state, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.taskID == nil ? "Finito" : "Up Next")
                    .font(Theme.text(13, .semibold))
                    .italic()
                    .foregroundStyle(Theme.accent)
                Text(state.title)
                    .font(Theme.text(19, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                if state.remaining > 0 {
                    Text(MoreAfter.text(state.remaining))
                        .font(Theme.text(13))
                        .foregroundStyle(Theme.faded)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }
}

/// The task's circle: tapping it finishes the task. Once the list is done, a filled check.
private struct FinishButton: View {
    let state: UpNextAttributes.ContentState
    let size: CGFloat

    var body: some View {
        if let id = state.taskID {
            Button(intent: FinishLiveTaskIntent(taskID: id)) {
                Circle()
                    .strokeBorder(Theme.pomodoro, lineWidth: 2)
                    .frame(width: size, height: size)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Finish \(state.title)"))
        } else {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: size * 0.9))
                .foregroundStyle(Theme.butter, Theme.pomodoro)
                .accessibilityHidden(true)
        }
    }
}

private enum MoreAfter {
    static func text(_ count: Int) -> LocalizedStringKey {
        count == 1 ? "1 more after it" : "\(count) more after it"
    }
}
#endif
