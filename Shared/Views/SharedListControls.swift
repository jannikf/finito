import CloudKit
import SwiftUI

/// Settings' shared list: start one and invite someone, see who it's with, stop sharing it
/// or leave it. Tasks are put on it from their Plan choices.
struct SharedListControls: View {
    let sync: CloudSync?
    var compact = false
    @Environment(FinitoStore.self) private var store
    @State private var confirming = false
    @State private var working = false

    private var textSize: CGFloat { compact ? 13 : 14 }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 10) {
            if let sync {
                content(sync)
            } else {
                note(String(localized: "Off in demo mode"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task { await sync?.refreshShare() }
    }

    @ViewBuilder
    private func content(_ sync: CloudSync) -> some View {
        switch store.sharedList {
        case nil:
            note(String(localized: "Share a list with a partner or your household. What you put on it shows on Today for each of you; everything else stays private."))
            ShareLink(item: sync.invite, preview: SharePreview(Text("Finito shared list"))) {
                label("Share a list…", icon: "person.2")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("startSharedList")
        case let list? where list.isOwn:
            note(sync.sharedWith.isEmpty
                 ? String(localized: "Not shared with anyone yet. Invite someone, then put tasks on it from their Plan.")
                 : String(localized: "Shared with \(sync.sharedWith.formatted(.list(type: .and)))."))
            ShareLink(item: sync.invite, preview: SharePreview(Text("Finito shared list"))) {
                label("Invite someone", icon: "person.badge.plus")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("inviteSharedList")
            destructive("Stop sharing") {
                await sync.stopSharing()
            }
        case _?:
            note(sync.sharedWith.isEmpty
                 ? String(localized: "You’re on a shared list.")
                 : String(localized: "Shared by \(sync.sharedWith.formatted(.list(type: .and)))."))
            destructive("Leave the shared list") {
                await sync.leaveSharedList()
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Theme.text(textSize))
            .foregroundStyle(Theme.faded)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func label(_ title: LocalizedStringKey, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: compact ? 13 : 15, weight: .semibold))
            Text(title)
                .font(Theme.text(compact ? 15 : 16.5, .semibold))
        }
        .foregroundStyle(Theme.accent)
        .frame(minHeight: compact ? 30 : 44)
        .contentShape(Rectangle())
    }

    /// Stop sharing or leave, once confirmed.
    private func destructive(_ title: LocalizedStringKey, action: @escaping () async -> Void) -> some View {
        Button {
            confirming = true
        } label: {
            Text(title)
                .font(Theme.text(compact ? 15 : 16.5, .semibold))
                .foregroundStyle(Theme.pomodoro)
                .frame(minHeight: compact ? 30 : 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(working)
        .confirmationDialog(title, isPresented: $confirming, titleVisibility: .visible) {
            Button(title, role: .destructive) {
                working = true
                Task {
                    await action()
                    working = false
                }
            }
        } message: {
            Text(store.sharedList?.isOwn == true
                 ? "Its tasks come back to your own list, and the others lose them."
                 : "Its tasks leave your Today. They stay on the list for the others.")
        }
        .accessibilityIdentifier("endSharedList")
    }
}

/// In a task's Plan choices: put it on the shared list, or take it off. The task becomes a
/// new one there (a record can't change lists), so the choices close after.
struct SharedListChoice: View {
    let taskID: UUID
    var compact = false
    var onMoved: () -> Void
    @Environment(FinitoStore.self) private var store

    var body: some View {
        let shared = (store.task(taskID) ?? store.laterTask(taskID))?.list != nil
        Button {
            guard let title = (store.task(taskID) ?? store.laterTask(taskID))?.title else { return }
            withAnimation(.snappy) { _ = store.setShared(taskID, !shared) }
            Announce.say(shared ? String(localized: "\(title) is off the shared list")
                                : String(localized: "\(title) is on the shared list"))
            onMoved()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: shared ? "person.2.slash" : "person.2")
                    .font(.system(size: compact ? 13 : 15, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 22)
                Text(shared ? "Take off the shared list" : "Put on the shared list")
                    .font(Theme.text(compact ? 15 : 17, .medium))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
            }
            .frame(minHeight: compact ? 32 : 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sharedListChoice")
    }
}
