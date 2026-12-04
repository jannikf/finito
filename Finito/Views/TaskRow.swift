import SwiftUI

/// Where the tick-off circles sit, measured from the list's inset: the Up Next card's circle
/// and the circles below it share one centre line.
enum RowMetrics {
    static let checkCentre: CGFloat = 27
}

struct TaskRow: View {
    let task: TaskItem
    let isFirst: Bool
    let isStruck: Bool
    let frameBook: FrameBook
    @Binding var editingID: UUID?
    var onComplete: () -> Void
    var onRename: (String) -> Void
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

    var showsDivider = false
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
    @Environment(\.taskSlide) private var taskSlide
    private var isEditing: Bool { editingID == task.id }
    private var showsEditor: Bool { isEditing || handingOver.wrappedValue == task.id }
    private var titleFont: Font { isFirst ? Theme.text(24, .semibold) : Theme.text(17, .medium) }
    /// The same as the title, so a renamed task doesn't change size when it's saved.
    private var editorFont: Font { titleFont }

    var body: some View {
        Group {
            if isFirst { upNext } else { row }
        }
        .background {
            GeometryReader { g in
                Color.clear
                    .onAppear { frameBook.frames[task.id] = g.frame(in: .global) }
                    .onChange(of: g.frame(in: .global)) { _, f in frameBook.frames[task.id] = f }
            }
        }
        .contentShape(Rectangle())
        // Editing can start from elsewhere (Backspace on the row below): start from the title.
        .onChange(of: isEditing) { _, editing in
            if editing { draft = task.title; handedOn = nil }
        }
    }

    /// The first task on its own paper card (102pt in the sketch).
    private var upNext: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 30)
                .padding(.leading, RowMetrics.checkCentre - 22)
            VStack(alignment: .leading, spacing: 8) {
                UpNextLabel()
                if showsEditor { editor } else { titleText }
            }
            .padding(.leading, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            grip
        }
        .padding(.trailing, 18)
        .padding(.top, 17)
        .padding(.bottom, 22)
        .frame(minHeight: 102)
        // Swiping to remove slides the task along inside the card; the paper stays put.
        .offset(x: taskSlide)
        .clipShape(Rectangle())
        .modifier(CardPaper(drawn: !lifted, tape: tapeHeld ? nil : task.id))
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 20)
                .padding(.leading, RowMetrics.checkCentre - 22)
            Group {
                if showsEditor { editor } else { titleText }
            }
            .padding(.leading, 4)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            grip
                .padding(.trailing, 6)
        }
        .frame(minHeight: 45)
        // Swiping to remove slides the task along; the ruled line stays put.
        .offset(x: taskSlide)
        .clipShape(Rectangle())
        .overlay(alignment: .bottom) {
            if showsDivider && !lifted {
                SketchRule(opacity: 0.61)
                    .padding(.leading, RowMetrics.checkCentre + 20)
                    .offset(y: 1)
            }
        }
    }

    /// Only on the lifted slip: shows it's being carried.
    @ViewBuilder
    private var grip: some View {
        if lifted { SketchGlyph(kind: .grip, size: 20).frame(width: 29, height: 29) }
    }

    private func completeButton(size: CGFloat) -> some View {
        HoldCheck(size: size, isStruck: isStruck, title: task.title, isUpNext: isFirst, onComplete: onComplete)
    }

    private var titleText: some View {
        Text(task.title)
            .font(titleFont)
            .foregroundStyle(isStruck ? Theme.faded : Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .overlay {
                StrikeLine()
                    .trim(from: 0, to: isStruck ? 1 : 0)
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isStruck else { return }
                if let current = editingID, current != task.id { handingOver.wrappedValue = current }
                draft = task.title
                editingID = task.id
                takeFocus()
            }
            .accessibilityValue(isFirst ? "Up next" : "")
            .accessibilityHint("Tap to edit")
            .accessibilityAddTraits(.isButton)
    }

    /// The title in a field with a red pencil outline, as in the sketch.
    private var editor: some View {
        TextField("Task", text: $draft, axis: .vertical)
            .font(editorFont)
            .foregroundStyle(Theme.ink)
            .tint(Theme.accent)
            .modifier(EditorFocus(focus: focus, local: $focused, id: task.id))
            // Return opens a new task under this one, as a new line does in a note. Then
            // there's no submit: submitting ends the editing, and the keyboard would dip
            // before the new row took it. Return types a line break instead, caught below.
            .modifier(SubmitUnlessReturn(returns: onReturn != nil, action: submit))
            // The outline is drawn out into the row's own spacing rather than padding the
            // text, so starting or ending a rename doesn't move or resize anything. On the
            // right it stays inside the row, which clips.
            .padding(.trailing, 7)
            .background {
                SketchShape(radius: 7, wobble: 0.4).fill(Theme.paper)
                    .overlay { PencilStroke(shape: SketchShape(radius: 7, wobble: 0.4), color: Theme.accent, opacity: 1, width: 1.3) }
                    .padding(.leading, -7)
                    .padding(.vertical, -6)
            }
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
