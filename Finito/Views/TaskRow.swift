import SwiftUI

struct TaskRow: View {
    let task: TaskItem
    let isFirst: Bool
    let isStruck: Bool
    let frameBook: FrameBook
    @Binding var editingID: UUID?
    var onComplete: () -> Void
    var onRename: (String) -> Void
    var onRemove: (() -> Void)? = nil
    /// The list's shared focus. Moving straight from one task to another hands it over in
    /// one go, so the keyboard stays up instead of dropping and coming back.
    var focus: FocusState<UUID?>.Binding? = nil
    /// The task just left for another: its field stays until the new one has the keyboard,
    /// as the keyboard drops for a moment when no field holds it.
    var handingOver: Binding<UUID?> = .constant(nil)

    @State private var draft = ""
    /// Return has opened a new task under this one; until that row takes the keyboard,
    /// keys still arrive here, and they mustn't change this title.
    @State private var handedOn: String?
    @FocusState private var focused: Bool

    /// Drawn on the slip being dragged: a grip at the end, and no paper or rule of its own
    /// (the slip draws the paper, so it can stretch between a row and the card).
    var lifted = false
    /// While a task is carried, the list reorders under the finger: the tape waits for the
    /// drop, rather than rolling onto a card that is only a preview.
    var tapeHeld = false
    /// Return while renaming: the list opens a new task under this one.
    var onReturn: (() -> Void)? = nil
    /// Backspace once the title has been cleared: the list removes the task.
    var onBackspaceEmpty: (() -> Void)? = nil
    /// The task comes back on a schedule: a small mark after its title.
    var repeats = false
    /// The repeat icon at the end of the rename field: choose how the task repeats.
    var onRepeat: (() -> Void)? = nil
    /// Up Next only: a focus timer for it.
    var onFocus: (() -> Void)? = nil
    /// Suggested for Up Next, and why: a chip at the row's end that moves it there.
    var hint: UpNextAdvisor.Reason? = nil
    var onHint: () -> Void = {}
    /// VoiceOver's stand-ins for dragging: move up, down, to Up Next.
    var moves: [RowAction] = []
    /// Its menu is open: the task is marked, so it's clear which one the menu is for.
    var menuOpen = false
    private var isEditing: Bool { editingID == task.id }
    private var showsEditor: Bool { isEditing || handingOver.wrappedValue == task.id }
    /// The same as the title, so a renamed task doesn't change size when it's saved.
    private var editorFont: Font { TaskTitleStyle.font(isFirst: isFirst) }

    var body: some View {
        Group {
            if isFirst { upNext } else { row }
        }
        .reportsFrame(to: frameBook, id: task.id)
        .contentShape(Rectangle())
        // Editing can start from elsewhere (Backspace on the row below): start from the title.
        .onChange(of: isEditing) { _, editing in
            if editing { draft = task.title; handedOn = nil }
        }
    }

    /// The first task on its own paper card (102pt in the sketch).
    private var upNext: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 28)
                .padding(.leading, RowMetrics.checkCentre - 22)
            VStack(alignment: .leading, spacing: 6) {
                UpNextLabel()
                    .frame(maxWidth: .infinity, alignment: .leading)
                if showsEditor { editorRow } else { titleText }
            }
            .padding(.leading, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            grip
        }
        .padding(.trailing, 18)
        .padding(.top, 14)
        .padding(.bottom, 19)
        .frame(minHeight: 88)
        .overlay(alignment: .bottomTrailing) {
            if !isEditing { UpNextEstimate(minutes: task.estimate) }
        }
        // In the card's corner, as far from its top as from its right edge.
        .overlay(alignment: .topTrailing) {
            if let onFocus, !lifted, !isEditing {
                FocusChip(task: task, timer: .shared, action: onFocus)
                    .padding(.top, FocusChip.cornerInset - FocusChip.tapRoom)
                    .padding(.trailing, FocusChip.cornerInset)
            }
        }
        // Inside the card's paper.
        .menuMarked(menuOpen, inset: EdgeInsets(top: 7, leading: 7, bottom: 9, trailing: 7), radius: 10)
        .clipShape(Rectangle())
        .modifier(CardPaper(drawn: !lifted, tape: tapeHeld ? nil : task.id))
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 22)
                .padding(.leading, RowMetrics.checkCentre - 22)
            Group {
                if showsEditor { editorRow } else { titleText }
            }
            .padding(.leading, 4)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            grip
                .padding(.trailing, 6)
        }
        .frame(minHeight: 45)
        .overlay(alignment: .trailing) {
            if let hint, !showsEditor, !lifted, !isStruck {
                UpNextHintChip(reason: hint, action: onHint)
                    .padding(.trailing, 4)
                    .transition(.opacity)
            }
        }
        .clipShape(Rectangle())
        .menuMarked(menuOpen)
    }

    /// Only on the lifted slip: shows it's being carried.
    @ViewBuilder
    private var grip: some View {
        if lifted { LiftedGrip() }
    }

    private func completeButton(size: CGFloat) -> some View {
        CompleteCheck(size: size, isStruck: isStruck, title: task.title, isUpNext: isFirst, onComplete: onComplete)
            .rowActions(voiceActions)
    }

    private var titleText: some View {
        TaskTitleText(title: task.title, isFirst: isFirst, isStruck: isStruck, repeats: repeats,
                      fromReminders: task.reminder != nil, estimate: isFirst ? nil : task.estimate,
                      shared: task.list != nil)
            .padding(.trailing, Self.repeatSlot)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isStruck else { return }
                // The old field stays only while it holds the keyboard; it goes once it loses
                // it. One tapped too quickly to have taken the keyboard never loses it, and
                // would stay open beside this one, so it simply closes.
                if let current = editingID, current != task.id, focus?.wrappedValue == current {
                    handingOver.wrappedValue = current
                }
                draft = task.title
                editingID = task.id
                takeFocus()
            }
            .accessibilityValue([isFirst ? String(localized: "Up next") : nil,
                                 repeats ? String(localized: "Repeats") : nil,
                                 task.reminder != nil ? String(localized: "From Reminders") : nil,
                                 task.list != nil ? String(localized: "On the shared list") : nil,
                                 task.estimate.map { String(localized: "About \(Estimate.spoken($0))") }].compactMap { $0 }.joined(separator: ", "))
            .accessibilityHint("Edits the task")
            .accessibilityAddTraits(.isButton)
            .rowActions(voiceActions)
    }

    /// The same actions on the check and on the title, wherever VoiceOver rests: swipe to
    /// delete and drag to reorder have no VoiceOver gesture.
    private var voiceActions: [RowAction] {
        guard !isStruck else { return [] }
        return (onRemove.map { [RowAction(name: String(localized: "Delete task"), perform: $0)] } ?? []) + moves
    }

    /// The rename field, and after it the plan icon.
    /// The row must keep the title's height while editing: the icon's slot is only as tall as
    /// a hairline, and its 40pt tap area hangs over it without taking part in the layout.
    private var editorRow: some View {
        HStack(alignment: .center, spacing: 0) {
            editor
            Color.clear
                // Less the 7 the field keeps for its outline, so its text is as wide as the title.
                .frame(width: Self.repeatSlot - 7, height: 1)
                .overlay {
                    if let onRepeat, isEditing {
                        Button(action: onRepeat) {
                            SketchGlyph(kind: .plan, size: isFirst ? 22 : 19, color: repeats ? Theme.accent : Theme.ink)
                                .frame(width: 40, height: 40)
                                .contentShape(Rectangle())
                                .offset(x: 3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Plan or Repeat")
                        .accessibilityIdentifier("repeatButton")
                    }
                }
        }
    }

    /// Room kept after the title for the repeat icon, editing or not, so the title wraps at the
    /// same width in both and starting a rename never changes the row's height.
    static let repeatSlot: CGFloat = 46

    /// The title in a field with a red pencil outline, as in the sketch.
    private var editor: some View {
        TextField("Task", text: $draft, axis: .vertical)
            .font(editorFont)
            .foregroundStyle(Theme.ink)
            // Only the task being edited looks active. A field still holding the keyboard on its
            // way to another task is drawn as the plain title: no cursor, box or repeat icon,
            // so two fields never look open at once, however long the hand-over takes.
            .tint(isEditing ? Theme.accent : .clear)
            .modifier(EditorFocus(focus: focus, local: $focused, id: task.id))
            // Return opens a new task under this one, as a new line does in a note. Then
            // there's no submit: submitting ends the editing, and the keyboard would dip
            // before the new row took it. Return types a line break instead, caught below.
            .modifier(SubmitUnlessReturn(returns: onReturn != nil, action: submit))
            // The outline is drawn out into the row's own spacing rather than padding the
            // text, so starting or ending a rename doesn't move or resize anything. On the
            // right it stays inside the row, which clips.
            .padding(.trailing, 7)
            .renameOutline(trailing: false, shown: isEditing)
            .onChange(of: draft) { old, new in
                if let handedOn { if new != handedOn { draft = handedOn }; return }
                // Vertical-axis fields insert newlines on Return; treat that as submit, or as
                // a new line in a note: a new task under this one.
                if new.contains("\n") {
                    draft = new.replacingOccurrences(of: "\n", with: "")
                    submit()
                    return
                }
                guard onBackspaceEmpty != nil else { return }
                // A field reports no Backspace once it's empty, so an empty title holds an
                // invisible character: deleting that is the Backspace that removes the task.
                if new.isEmpty {
                    if old == Self.holder { onBackspaceEmpty?() } else { draft = Self.holder }
                } else if new != Self.holder, new.contains(Self.holder) {
                    draft = new.replacingOccurrences(of: Self.holder, with: "")
                }
            }
            .onAppear { takeFocus() }
            .onChange(of: hasFocus) { _, isFocused in
                if !isFocused { commit() }
            }
            // Tapping another task moves the editing on before this field hears it lost focus.
            .onDisappear { onRename(typed) }
    }

    /// Zero-width, standing in an emptied title so the next Backspace can be seen.
    private static let holder = "\u{200B}"
    /// What was typed, without the stand-in.
    private var typed: String { draft.replacingOccurrences(of: Self.holder, with: "") }

    private var hasFocus: Bool {
        if let focus { return focus.wrappedValue == task.id }
        return focused
    }

    private func takeFocus() {
        if let focus { focus.wrappedValue = task.id } else { focused = true }
    }

    /// Return: saves the title and, when the list takes it, opens a new task underneath;
    /// this field keeps the keyboard until the new one takes it.
    private func submit() {
        guard let onReturn else { commit(); return }
        let title = draft.replacingOccurrences(of: "\n", with: "")
        onRename(title.replacingOccurrences(of: Self.holder, with: ""))
        handedOn = title
        onReturn()
    }

    /// Saves what was typed (an unchanged or empty title is left alone by the store), and
    /// ends the editing unless it has already moved on to another task.
    private func commit() {
        onRename(typed)
        if isEditing { editingID = nil }
        if handingOver.wrappedValue == task.id { handingOver.wrappedValue = nil }
    }
}

/// The list's shared focus when there is one; the slip being carried has its own.
private struct EditorFocus: ViewModifier {
    let focus: FocusState<UUID?>.Binding?
    let local: FocusState<Bool>.Binding
    let id: UUID
    func body(content: Content) -> some View {
        if let focus { content.focused(focus, equals: id) } else { content.focused(local) }
    }
}

/// The Up Next card's paper, left off on the lifted slip, which draws its own.
private struct CardPaper: ViewModifier {
    let drawn: Bool
    var tape: AnyHashable? = nil
    func body(content: Content) -> some View {
        if drawn { content.notebookCard(tapeRoll: tape) } else { content }
    }
}

/// Submits on Return only where Return doesn't open a new task.
private struct SubmitUnlessReturn: ViewModifier {
    let returns: Bool
    let action: () -> Void
    func body(content: Content) -> some View {
        if returns { content } else { content.submitLabel(.done).onSubmit(action) }
    }
}
