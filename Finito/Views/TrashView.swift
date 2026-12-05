import SwiftUI
import UIKit

/// The trash can in Today's bottom-left corner: every deleted task, newest first, each with a
/// Restore that puts it back at the end of today's list.
struct TrashView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var confirmingEmpty = false
    /// The fold, on the Duo opened up: Gazza and the note on the left page, the bin's
    /// contents on the right.
    var foldX: CGFloat? = nil
    /// Where the bin has a column of its own, it closes the trash: no Back, and the page wears
    /// the wordmark like every other.
    var binTurnsBack = false

    var body: some View {
        SketchPage(title: "Trash", subtitle: subtitle, back: binTurnsBack ? nil : { dismiss() },
                   trailing: store.trashed.isEmpty ? nil : (title: "Empty Trash", action: { confirmingEmpty = true }),
                   headerID: "trashHeader", showsWordmark: binTurnsBack) {
            if let foldX, !store.trashed.isEmpty {
                spread(foldX: foldX)
            } else {
                column
            }
        }
        .alert(emptyTitle, isPresented: $confirmingEmpty) {
            Button("Empty Trash", role: .destructive, action: emptyTrash)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can’t undo this.")
        }
    }

    private var note: some View {
        Text("Restored tasks go back on today’s list. The rest go after \(FinitoStore.trashKeepsDays) days.")
            .font(Theme.hand(25))
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .rotationEffect(.degrees(-3))
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(Array(store.trashed.enumerated()), id: \.element.id) { index, item in
                TrashedRow(item: item, showsRule: index < store.trashed.count - 1) { restore(item) }
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .notebookCard(tilted: false)
    }

    private func spread(foldX: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                note
                    .padding(.top, 20)
                    .frame(maxWidth: 340, alignment: .leading)
                Spacer(minLength: 12)
                ReferenceGazza(asset: "GazzaRescue")
                    .frame(width: 230, height: 245)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 24)
            }
            .accessibilityElement(children: .combine)
            .padding(.horizontal, sketchInset)
            .frame(width: foldX)
            ScrollView {
                rows
                    .padding(.horizontal, sketchInset)
                    .padding(.top, 20)
                    .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var column: some View {
        ScrollView {
            if store.trashed.isEmpty {
                empty
                    .padding(.horizontal, sketchInset)
                    // Centred on the page as a whole, not just the room under the title.
                    .padding(.bottom, 160)
                    .containerRelativeFrame(.vertical)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 0) {
                        note.frame(maxWidth: .infinity, alignment: .leading)
                        ReferenceGazza(asset: "GazzaRescue").frame(width: 170, height: 180)
                    }
                    .accessibilityElement(children: .combine)
                    rows
                }
                .padding(.horizontal, sketchInset)
                .padding(.top, 20)
                .padding(.bottom, 28)
            }
        }
        .scrollIndicators(.hidden)
    }

    private var emptyTitle: String {
        let count = store.trashed.count
        return count == 1 ? "Delete 1 task for good?" : "Delete \(count) tasks for good?"
    }

    private func emptyTrash() {
        if hapticsOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        withAnimation(reduceMotion ? nil : .snappy) { store.emptyTrash() }
        UIAccessibility.post(notification: .announcement, argument: "Trash emptied")
    }

    private var subtitle: String? {
        let count = store.trashed.count
        return count == 0 ? nil : count == 1 ? "1 deleted task" : "\(count) deleted tasks"
    }

    private var empty: some View {
        VStack(spacing: 14) {
            ReferenceGazza(asset: "GazzaRescue").frame(height: 210)
            Text("The trash is empty")
                .font(Theme.text(25, .bold))
                .foregroundStyle(Theme.ink)
                .accessibilityIdentifier("trashEmpty")
            Text("Tasks you delete wait here for \(FinitoStore.trashKeepsDays) days, in case you want them back.")
                .font(Theme.text(16))
                .foregroundStyle(Theme.faded)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func restore(_ item: TrashedItem) {
        if hapticsOn { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        withAnimation(reduceMotion ? nil : .snappy) { _ = store.restoreFromTrash(item.id) }
        UIAccessibility.post(notification: .announcement, argument: "\(item.title) restored to today")
    }
}

/// A deleted task: its title, when it was deleted, and Restore.
private struct TrashedRow: View {
    let item: TrashedItem
    var showsRule = true
    let onRestore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(Theme.text(17, .medium))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(deleted)
                        .font(Theme.text(13))
                        .foregroundStyle(Theme.faded)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                Button("Restore", action: onRestore)
                    .font(Theme.text(15, .bold))
                    .foregroundStyle(Theme.doneText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .sketchCard(radius: 10, strength: 0.6)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Restore \(item.title)")
                    .accessibilityIdentifier("restore-\(item.title)")
            }
            .padding(.vertical, 11)
            if showsRule { SketchRule(opacity: 0.55) }
        }
    }

    private var deleted: String {
        let calendar = Calendar.current
        let time = item.trashedAt.formatted(.dateTime.hour().minute())
        if calendar.isDateInToday(item.trashedAt) { return "Deleted today, \(time)" }
        if calendar.isDateInYesterday(item.trashedAt) { return "Deleted yesterday, \(time)" }
        return "Deleted \(item.trashedAt.formatted(.dateTime.day().month(.abbreviated)))"
    }
}

/// The trash can in Today's bottom-left corner, opening the trash. On a round paper button,
/// the +'s quieter partner, so tasks scrolling under it are covered rather than showing through.
struct TrashButton: View {
    let count: Int
    /// Bumped as a deleted task lands in it.
    var bounce = 0
    /// The paper button's width; the bin keeps its place in it.
    var size: CGFloat = 48
    /// Just the bin, without the paper button: where nothing scrolls under it to cover.
    var bare = false
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            let circle = Circle()
            ZStack {
                if !bare {
                    circle.fill(Theme.slip)
                    PencilStroke(shape: circle, opacity: 0.45, width: 1)
                }
            // The enamel bin from Gazza's rescue picture: paper spilling out once it holds something.
            Image(decorative: count == 0 ? "BinEmpty" : "BinFull")
                .resizable().scaledToFit()
                // Bare, it fills more of its room, to stand with the icons beside it.
                .frame(width: size * (bare ? 0.8 : 2 / 3), height: size * (bare ? 0.8 : 2 / 3))
                .offset(y: 1)
                // A little jolt as a task drops in.
                .keyframeAnimator(initialValue: CGFloat(1), trigger: reduceMotion ? 0 : bounce) { bin, scale in
                    bin.scaleEffect(x: 2 - scale, y: scale, anchor: .bottom)
                } keyframes: { _ in
                    CubicKeyframe(0.86, duration: 0.08)
                    SpringKeyframe(1, duration: 0.35, spring: .bouncy)
                }
            }
            .frame(width: size, height: size)
            .shadow(color: Theme.ink.opacity(bare ? 0 : 0.18), radius: 5, y: 3)
            .contentShape(Circle())
        }
        .buttonStyle(PopButtonStyle())
        .accessibilityLabel("Trash")
        .accessibilityValue(count == 0 ? "Empty" : count == 1 ? "1 task" : "\(count) tasks")
        .accessibilityIdentifier("trashButton")
    }
}
