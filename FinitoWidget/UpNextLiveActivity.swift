#if os(iOS)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// The running focus on the Lock Screen and in the Dynamic Island: its task, with a button
/// to finish it, and the time left.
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
                        HStack(alignment: .firstTextBaseline) {
                            Text(state.taskID == nil ? "Finito" : "Focus")
                                .font(.system(size: 12, weight: .semibold))
                                .textCase(.uppercase)
                                .foregroundStyle(Theme.pomodoro)
                            Spacer(minLength: 8)
                            TimeLeft(state: state)
                                .font(.system(size: 20, weight: .semibold))
                                .frame(width: 70, alignment: .trailing)
                        }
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
                Image(systemName: state.pausedLeft == nil ? "timer" : "pause.fill")
                    .foregroundStyle(Theme.pomodoro)
            } compactTrailing: {
                TimeLeft(state: state)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: state.pausedLeft == nil ? "timer" : "pause.fill")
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
                Text(state.taskID == nil ? "Finito" : "Focus")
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
            TimeLeft(state: state)
                .font(Theme.text(24, .semibold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: 96, alignment: .trailing)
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

/// The focus's time left: counting down while it runs, still while it's paused.
private struct TimeLeft: View {
    let state: UpNextAttributes.ContentState

    var body: some View {
        Group {
            if let left = state.pausedLeft {
                Text(Duration.seconds(left.rounded(.up)).formatted(.time(pattern: .minuteSecond)))
            } else if let end = state.focusEnd {
                Text(timerInterval: Date.now...max(end, .now), countsDown: true)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .multilineTextAlignment(.trailing)
        .foregroundStyle(state.pausedLeft == nil ? Theme.pomodoro : Theme.faded)
    }
}

private enum MoreAfter {
    static func text(_ count: Int) -> LocalizedStringKey {
        count == 1 ? "1 more after it" : "\(count) more after it"
    }
}
#endif
