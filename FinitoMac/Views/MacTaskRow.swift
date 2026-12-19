import AppKit
import SwiftUI

/// A task in the side panel, drawn as in the Finito sketches: the first task on the Up Next
/// card, the rest as pencil rows. Delete is in the row's menu.
struct MacTaskRow: View {
    let task: TaskItem
    let isFirst: Bool
    let isStruck: Bool
    let frameBook: FrameBook
    @Binding var editingID: UUID?
    var onComplete: () -> Void
    var onRename: (String) -> Void
    var onDelete: () -> Void
    var onMoveToTop: (() -> Void)?
    var showsDivider = false
    /// Drawn on the slip being dragged: a grip, and no paper of its own
    /// (the slip draws that, so it can stretch between a row and the card).
    var lifted = false
    /// While a task is carried, the rows reorder under the pointer: the tape waits for the
    /// drop, rather than rolling onto a card that is only a preview.
    var tapeHeld = false
    /// Return while renaming: a new task row opens under this one.
    var onReturn: (() -> Void)? = nil
    /// Backspace on the emptied title: this task goes, and the one above is edited.
    var onBackspaceEmpty: (() -> Void)? = nil
    /// The task comes back on a schedule: a small repeat mark follows its title.
    var repeats = false
    /// The task whose repeat popover is open, if any.
    var repeatingID: Binding<UUID?> = .constant(nil)
    /// VoiceOver's stand-ins for dragging: move up, down, to Up Next.
    var moves: [RowAction] = []
    /// Planned for later from the menu: off today's list.
    var onPlan: (TaskPlan) -> Void = { _ in }
    /// Off today's list until tomorrow or next Monday, from the menu.
    var onPostpone: (Postpone) -> Void = { _ in }
    /// Up Next only: a focus timer for it.
    var onFocus: (() -> Void)? = nil
    /// Suggested for Up Next, and why: a chip at the row's end that moves it there.
    var hint: UpNextAdvisor.Reason? = nil
    @Environment(FinitoStore.self) private var store
    @State private var draft = ""
    /// The field has this task's title to start from. Editing can start from the list
    /// (Return, Backspace), and the field mustn't open on a stale draft.
    @State private var draftLoaded = false
    @State private var hovering = false
    /// The right-click menu is open: the task is marked, so it's clear which one it's for.
    @State private var menuOpen = false
    /// How wide Focus and the estimate are in the Up Next card's bottom corner: the title
    /// keeps clear of them.
    @State private var cornerWidth: CGFloat = 0
    @AppStorage(Feature.estimates.key) private var estimatesOn = true

    private var isEditing: Bool { editingID == task.id }
    private var choosingRepeat: Binding<Bool> {
        Binding(get: { repeatingID.wrappedValue == task.id },
                set: { if !$0, repeatingID.wrappedValue == task.id { repeatingID.wrappedValue = nil } })
    }
    /// The title's font for the native rename field, so the text doesn't change when editing starts.
    private var titleNSFont: NSFont {
        let size = TaskTitleStyle.size(isFirst: isFirst)
        return NSFont(name: Theme.avenirName(TaskTitleStyle.weight(isFirst: isFirst)), size: size)
            ?? .systemFont(ofSize: size, weight: isFirst ? .semibold : .medium)
    }

    var body: some View {
        Group {
            if isFirst { upNext } else { row }
        }
        .reportsFrame(to: frameBook, id: task.id)
        .contentShape(Rectangle())
        .transition(.opacity)
        .background(HoverTracker { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } })
        .background(ContextMenuWatch { menuOpen = $0 })
        .contextMenu {
            Button("Edit") { beginEditing() }
            if let onMoveToTop { Button("Move to Top", action: onMoveToTop) }
            if !lifted {
                Menu("Postpone") {
                    ForEach(Postpone.allCases, id: \.self) { until in
                        Button(until.name) { onPostpone(until) }
                    }
                }
                // A reminder has no Someday, and repeats as Reminders says.
                if Feature.someday.isOn, task.reminder == nil { Button("Move to Someday") { onPlan(.someday) } }
                Button(task.reminder == nil ? "Plan or Repeat…" : "Plan…") { repeatingID.wrappedValue = task.id }
            }
            Button("Mark as Done", action: onComplete)
            if !lifted, ThingsBridge.canSend(task), ThingsBridge.isInstalled {
                Button("Send to Things") { ThingsBridge.send(task.id, in: store) }
            }
            Divider()
            Button("Delete", role: .destructive, action: onDelete)
        }
        .popover(isPresented: choosingRepeat, arrowEdge: .trailing) {
            MacRepeatPopover(taskID: task.id)
        }
        .onChange(of: isEditing, initial: true) { _, editing in
            if editing, !draftLoaded { draft = task.title }
            draftLoaded = editing
        }
    }

    /// The first task on its own paper card (102pt in the sketch).
    @ViewBuilder
    private var upNext: some View {
        if lifted { upNextContent } else {
            upNextContent.notebookCard(tapeRoll: tapeHeld ? nil : task.id)
        }
    }

    private var upNextContent: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 28)
                .padding(.leading, RowMetrics.checkCentre - 19)
            VStack(alignment: .leading, spacing: 6) {
                UpNextLabel()
                    .frame(maxWidth: .infinity, alignment: .leading)
                title
                    // Clear of Focus in the corner below, editing or not, so the title wraps
                    // the same either way and a rename never changes the card's height.
                    .padding(.trailing, max(0, cornerWidth + FocusChip.cornerInset + 6 - 12 - 29))
            }
            .padding(.leading, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailingControl(showsTools: false)
        }
        .padding(.trailing, 12)
        .padding(.top, 14)
        .padding(.bottom, 19)
        .frame(minHeight: 88)
        // The hover tools sit in the top corner, Focus and the estimate in the bottom one.
        .overlay(alignment: .topTrailing) {
            if !lifted, !isEditing, hovering, !isStruck {
                hoverTools
                    .padding(.top, FocusChip.cornerInset - 2)
                    .padding(.trailing, FocusChip.cornerInset - 2)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !lifted { bottomCorner }
        }
        // Inside the card's paper.
        .menuMarked(menuOpen && !lifted, inset: EdgeInsets(top: 7, leading: 7, bottom: 9, trailing: 7), radius: 10)
    }

    /// The estimate, then Focus, as far from the card's bottom as from its right edge. Hidden
    /// rather than removed while editing, so its width (and the title's) stays put.
    private var bottomCorner: some View {
        HStack(spacing: 10) {
            if let minutes = task.estimate, estimatesOn {
                Text(Estimate.short(minutes))
                    .font(Theme.text(15, .medium))
                    .foregroundStyle(Theme.faded)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            if let onFocus {
                FocusChip(task: task, timer: .shared, action: onFocus)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cornerWidth = $0 }
        .padding(.bottom, FocusChip.cornerInset - FocusChip.tapRoom)
        .padding(.trailing, FocusChip.cornerInset)
        .opacity(isEditing ? 0 : 1)
        .allowsHitTesting(!isEditing)
    }

    /// Plan or repeat, and delete: shown while the pointer is over the task.
    private var hoverTools: some View {
        HStack(spacing: 2) {
            RowScheduleButton(repeats: repeats, hasReminder: task.reminder != nil) {
                repeatingID.wrappedValue = task.id
            }
            RowTrashButton(action: onDelete)
        }
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 22)
                .padding(.leading, RowMetrics.checkCentre - 14)
            title
                .padding(.leading, 9)
                .padding(.vertical, 10)
            trailingControl(showsTools: true)
                .padding(.trailing, 6)
        }
        .frame(minHeight: 45)
        .overlay(alignment: .trailing) {
            if let hint, let onMoveToTop, !isEditing, !lifted, !isStruck, !hovering {
                UpNextHintChip(reason: hint, action: onMoveToTop)
                    .padding(.trailing, 6)
                    .transition(.opacity)
            }
        }
        .background {
            if hovering && !menuOpen && !isEditing && !lifted {
                SketchShape(radius: 9).fill(Theme.slip.opacity(0.7))
            }
        }
        .menuMarked(menuOpen && !lifted)
        .overlay(alignment: .bottom) {
            if showsDivider && !lifted {
                SketchRule(opacity: 0.61)
                    .padding(.leading, RowMetrics.checkCentre + 14)
                    .offset(y: 1)
            }
        }
    }

    /// The grip while dragged; otherwise plan-or-repeat and delete buttons that show while the
    /// pointer is over the row, so neither needs the right-click menu. The slot is always
    /// there, so the title never shifts. Up Next shows them in its top corner instead.
    private func trailingControl(showsTools: Bool) -> some View {
        Color.clear
            .frame(width: showsTools ? 58 : 29, height: 29)
            .overlay(alignment: .trailing) {
                if lifted {
                    LiftedGrip()
                } else if showsTools && hovering && !isEditing && !isStruck {
                    hoverTools
                        .transition(.opacity)
                }
            }
    }

    private func completeButton(size: CGFloat) -> some View {
        CompleteCheck(size: size, isStruck: isStruck, title: task.title, isUpNext: isFirst,
                  onComplete: onComplete, box: size + 8, highlighted: hovering && !isStruck && !lifted)
            .help("Mark as done")
            .rowActions(voiceActions)
    }

    /// The row's menu and hover trash, on the check and the title alike, for VoiceOver:
    /// neither the hover nor the drag reaches it.
    private var voiceActions: [RowAction] {
        guard !isStruck, !lifted else { return [] }
        var actions = [RowAction(name: String(localized: "Edit"), perform: beginEditing),
                       RowAction(name: String(localized: "Delete task"), perform: onDelete)]
        actions.append(RowAction(name: task.reminder == nil ? String(localized: "Repeat…") : String(localized: "Plan…")) {
            repeatingID.wrappedValue = task.id
        })
        actions += Postpone.allCases.map { until in RowAction(name: until.spoken) { onPostpone(until) } }
        return actions + moves
    }

    /// The title always sets the row's height; while editing, the field sits on top of it in
    /// a red-pencilled box, so the row doesn't jump when an edit starts or ends.
    private var title: some View {
        titleText
            .opacity(isEditing ? 0 : 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Pin the field's text baseline to the title's, so the text can't shift.
            .overlay(alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline)) {
                if isEditing && draftLoaded { editor }
            }
            .background { if isEditing { Color.clear.renameOutline() } }
    }

    private var titleText: some View {
        TaskTitleText(title: task.title, isFirst: isFirst, isStruck: isStruck, strikeWidth: 1.6, repeats: repeats,
                      fromReminders: task.reminder != nil, estimate: isFirst ? nil : task.estimate,
                      shared: task.list != nil)
            .contentShape(Rectangle())
            .onTapGesture { beginEditing() }
            .textPointer(!isStruck && !isEditing)
            .help("Click to edit")
            .accessibilityValue([isFirst ? String(localized: "Up next") : nil,
                                 repeats ? String(localized: "Repeats") : nil,
                                 task.reminder != nil ? String(localized: "From Reminders") : nil,
                                 task.list != nil ? String(localized: "On the shared list") : nil,
                                 task.estimate.map { String(localized: "About \(Estimate.spoken($0))") }].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint("Edits the task")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { beginEditing() }
            .rowActions(voiceActions)
    }

    private var editor: some View {
        InlineTextEditor(
            text: $draft,
            font: titleNSFont,
            onCommit: commit,
            onCancel: { editingID = nil },
            onReturn: onReturn.map { onReturn in
                { onRename(draft); onReturn() }
            },
            onBackspaceEmpty: onBackspaceEmpty
        )
    }

    private func beginEditing() {
        guard !isStruck else { return }
        draft = task.title
        draftLoaded = true
        editingID = task.id
    }

    private func commit() {
        guard isEditing else { return }
        onRename(draft)
        editingID = nil
    }
}

private struct TextPointer: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.pointerStyle(enabled ? .horizontalText : nil)
        } else {
            content.background(HoverTracker(cursor: enabled ? .iBeam : nil))
        }
    }
}

extension View {
    /// Shows the text (I-beam) pointer while hovering, to signal the text can be edited.
    func textPointer(_ enabled: Bool) -> some View { modifier(TextPointer(enabled: enabled)) }
}

/// The row's plan-or-repeat button: a little calendar, red once the task repeats.
struct RowScheduleButton: View {
    let repeats: Bool
    let hasReminder: Bool
    var identifier = "repeatButton"
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            SketchGlyph(kind: .plan, size: 16, color: repeats || hovering ? Theme.accent : Theme.faded)
                .frame(width: 29, height: 29)
                .background(hovering ? Theme.rule.opacity(0.45) : .clear, in: SketchShape(radius: 7))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(hasReminder ? "Plan…" : "Plan or Repeat…")
        .accessibilityLabel(hasReminder ? "Plan…" : "Plan or Repeat…")
        .accessibilityIdentifier(identifier)
    }
}

/// The row's delete button: a faded bin that turns red under the pointer.
private struct RowTrashButton: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(hovering ? Theme.accent : Theme.faded)
                .frame(width: 29, height: 29)
                .background(hovering ? Theme.rule.opacity(0.45) : .clear, in: SketchShape(radius: 7))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Delete")
        .accessibilityLabel("Delete")
        .accessibilityIdentifier("rowTrash")
    }
}
