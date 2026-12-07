import SwiftUI

/// At the end of Today's list: the next meeting, offered as a prep task (#15). A tap adds
/// it; the cross waves it away. Either way that meeting isn't offered again.
struct MeetingPrepRow: View {
    let meeting: MeetingPrep.Meeting
    var compact = false
    let add: () -> Void
    let dismiss: () -> Void

    private var time: String { meeting.start.formatted(date: .omitted, time: .shortened) }

    var body: some View {
        HStack(spacing: 10) {
            Button(action: add) {
                HStack(spacing: 10) {
                    SketchGlyph(kind: .plus, size: compact ? 14 : 16, color: Theme.accent)
                        .frame(width: compact ? 20 : 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(MeetingPrep.taskTitle(for: meeting))
                            .font(Theme.text(compact ? 14.5 : 15.5, .medium))
                            .foregroundStyle(Theme.ink.opacity(0.75))
                            .lineLimit(1)
                        Text("Your meeting at \(time)")
                            .font(Theme.text(compact ? 12 : 12.5))
                            .italic()
                            .foregroundStyle(Theme.faded)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Add a task: \(MeetingPrep.taskTitle(for: meeting)), before your meeting at \(time)"))
            .accessibilityIdentifier("meetingPrepAdd")
            Button(action: dismiss) {
                SketchGlyph(kind: .close, size: compact ? 11 : 13, color: Theme.faded)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Not now")
            .accessibilityIdentifier("meetingPrepDismiss")
        }
        .padding(.vertical, compact ? 6 : 8)
        .padding(.leading, compact ? 4 : 2)
        .background {
            SketchShape(radius: 12)
                .stroke(Theme.faded.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .padding(.top, compact ? 10 : 12)
    }
}

/// What the row offers for the list as it stands; `answeredNow` bumps after an answer so
/// the next meeting is looked at.
@MainActor
enum MeetingPrepOffer {
    static func current(on: Bool, tasks: [TaskItem], now: Date) -> MeetingPrep.Meeting? {
        guard on else { return nil }
        return MeetingPrep.offer(meetings: UpNextCalendar.shared.meetings, tasks: tasks,
                                 answered: MeetingPrep.answered, now: now)
    }
}
