import SwiftUI
import UIKit

/// The Trash as a sheet over Today: the notebook paper, a grab handle, half height to start
/// (all of it at accessibility text sizes, where half has no room), and up to full height.
private struct TrashSheet: ViewModifier {
    let on: Bool
    let startsTall: Bool

    func body(content: Content) -> some View {
        if on {
            content
                // The sheet starts under its handle, not under the status bar.
                .environment(\.pageTopIsSet, true)
                .padding(.top, 14)
                .background { SketchPaper().ignoresSafeArea() }
                .presentationDetents(startsTall ? [.large] : [.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground { SketchPaper() }
        } else {
            content
        }
    }
}

/// The trash can in Today's bottom-left corner: every deleted task, newest first, each with a
/// Restore that puts it back at the end of today's list.
struct TrashView: View {
    @Environment(FinitoStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SettingsKey.haptics) private var hapticsOn = true
    @State private var confirmingEmpty = false
    @State private var pageWidth: CGFloat = 0
    /// The fold, on the Duo opened up: Gazza and his line on the left page, the bin's
    /// contents on the right.
    var foldX: CGFloat? = nil
    /// Where the bin has a column of its own, it closes the trash: no Back, and the page wears
    /// the wordmark like every other.
    var binTurnsBack = false
    /// A sheet over Today on the iPhone: half height to start, pulled up for more, and swiped
    /// down to close, so no Back and no wordmark.
    var inSheet = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        page
            .modifier(TrashSheet(on: inSheet, startsTall: dynamicTypeSize.isAccessibilitySize))
    }

    private var page: some View {
        SketchPage(title: String(localized: "Trash"), subtitle: subtitle, back: binTurnsBack || inSheet ? nil : { dismiss() },
                   trailing: store.trashed.isEmpty ? nil : (title: String(localized: "Empty Trash"), action: { confirmingEmpty = true }),
                   headerID: "trashHeader", showsWordmark: binTurnsBack && !inSheet, titleScrolls: titleBesideGazza) {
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

    /// Gazza's word on the bin, over his head, the line reaching down to his beak.
    private func gazzaSays(size: CGFloat, width: CGFloat, height: CGFloat,
                           alignment: Alignment = .center) -> some View {
        VStack(spacing: 0) {
            GazzaSpeech(text: String(localized: "Kept for \(FinitoStore.trashKeepsDays) days, darling."), size: size,
                        pointer: SpeechPointer(at: 0.4, to: CGSize(width: 4, height: 22), bow: 5))
                .frame(width: width)
                // The line ends a little way into the portrait, just over his beak.
                .padding(.bottom, -height * 0.1)
                .zIndex(1)
            ReferenceGazza(asset: "GazzaRescue").frame(width: height * 0.94, height: height)
        }
        .frame(maxWidth: .infinity, alignment: alignment)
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

    /// In a single column with something in the bin, the title scrolls with the list, so Gazza
    /// can stand beside it rather than under it.
    private var titleBesideGazza: Bool { foldX == nil && !store.trashed.isEmpty }

    /// The title and count, where the header would put them.
    private var pageTitle: some View {
        VStack(alignment: .leading, spacing: 7) {
            NotebookTitle(title: String(localized: "Trash"), size: SketchNavHeader.titleSize)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.text(14, .medium))
                    .foregroundStyle(Theme.faded)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.top, SketchNavHeader.titleDrop)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func spread(foldX: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 12)
                gazzaSays(size: 26, width: 210, height: 245)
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

    /// The fold and the page's width, once the page is measured and the fold is on it.
    private var onFold: (fold: CGFloat, page: CGFloat)? {
        guard let foldX, foldX < pageWidth else { return nil }
        return (foldX, pageWidth)
    }

    private var column: some View {
        ScrollView {
            if store.trashed.isEmpty {
                empty
                    // On the Duo opened up, on the fold, and no wider than the room either side
                    // of it: the page ends at the button column, so its middle is short of the spine.
                    .frame(maxWidth: onFold.map { 2 * ($0.page - $0.fold) - 2 * sketchInset } ?? .infinity)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, sketchInset)
                    .offset(x: onFold.map { $0.fold - $0.page / 2 } ?? 0)
                    // Centred on the page as a whole, not just the room under the title.
                    .padding(.bottom, 160)
                    .containerRelativeFrame(.vertical)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    // Off to the right beside the title, standing on the card, so the list
                    // starts high up.
                    ZStack(alignment: .topLeading) {
                        // Smaller in the half-height sheet, so the first deleted tasks show.
                        gazzaSays(size: inSheet ? 21 : 24, width: inSheet ? 170 : 200, height: inSheet ? 120 : 180,
                                  alignment: .trailing)
                            .accessibilityElement(children: .combine)
                            // His line level with the count, below the title.
                            .padding(.top, inSheet ? 8 : 50)
                        pageTitle
                    }
                    .padding(.bottom, -GazzaTaskPortrait.cardOverlap)
                    .zIndex(1)
                    rows
                }
                .padding(.horizontal, sketchInset)
                .padding(.bottom, 28)
            }
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { pageWidth = $0 }
        .scrollIndicators(.hidden)
    }

    private var emptyTitle: String {
        let count = store.trashed.count
        return count == 1 ? String(localized: "Delete 1 task for good?") : String(localized: "Delete \(count) tasks for good?")
    }

    private func emptyTrash() {
        if hapticsOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        withAnimation(reduceMotion ? nil : .snappy) { store.emptyTrash() }
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Trash emptied"))
    }

    private var subtitle: String? {
        let count = store.trashed.count
        return count == 0 ? nil : count == 1 ? String(localized: "1 deleted task") : String(localized: "\(count) deleted tasks")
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
        UIAccessibility.post(notification: .announcement, argument: String(localized: "\(item.title) restored to today"))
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
        if calendar.isDateInToday(item.trashedAt) { return String(localized: "Deleted today, \(time)") }
        if calendar.isDateInYesterday(item.trashedAt) { return String(localized: "Deleted yesterday, \(time)") }
        return String(localized: "Deleted \(item.trashedAt.formatted(.dateTime.day().month(.abbreviated)))")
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            let circle = Circle()
            let dark = colorScheme == .dark
            ZStack {
                // Drawn on the page like the +, with no shadow: the outline sets it off, a
                // little stronger on the dark page.
                if !bare {
                    circle.fill(Theme.slip)
                    PencilStroke(shape: circle, opacity: dark ? 0.85 : 0.7, width: 1.2)
                }
            // The enamel bin from Gazza's rescue picture: paper spilling out once it holds something.
            Image(decorative: count == 0 ? "BinEmpty" : "BinFull")
                .resizable().scaledToFit()
                // Bare, it fills more of its room, to stand with the icons beside it.
                .frame(width: size * (bare ? 0.8 : 2 / 3), height: size * (bare ? 0.8 : 2 / 3))
                .offset(y: 1)
                // A darker rim on the dark page, so the bin sits in its circle rather than on it.
                .shadow(color: .black.opacity(dark ? 0.55 : 0), radius: 0.6)
                // A little jolt as a task drops in.
                .keyframeAnimator(initialValue: CGFloat(1), trigger: reduceMotion ? 0 : bounce) { bin, scale in
                    bin.scaleEffect(x: 2 - scale, y: scale, anchor: .bottom)
                } keyframes: { _ in
                    CubicKeyframe(0.86, duration: 0.08)
                    SpringKeyframe(1, duration: 0.35, spring: .bouncy)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(PopButtonStyle())
        .accessibilityLabel("Trash")
        .accessibilityValue(count == 0 ? "Empty" : count == 1 ? "1 task" : "\(count) tasks")
        .accessibilityIdentifier("trashButton")
    }
}
