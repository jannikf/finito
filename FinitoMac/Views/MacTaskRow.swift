import AppKit
import SwiftUI

/// A task in the side panel, drawn as in the Finito sketches: the first task on the Up Next
/// card, the rest as pencil rows. A small eraser appears on hover and removes after a hold.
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
    /// Drawn on the slip being dragged: a grip instead of the trash, and no paper of its own
    /// (the slip draws that, so it can stretch between a row and the card).
    var lifted = false
    /// While a task is carried, the rows reorder under the pointer: the tape waits for the
    /// drop, rather than rolling onto a card that is only a preview.
    var tapeHeld = false
    /// Return while renaming: a new task row opens under this one.
    var onReturn: (() -> Void)? = nil
    /// Backspace on the emptied title: this task goes, and the one above is edited.
    var onBackspaceEmpty: (() -> Void)? = nil
    @State private var draft = ""
    /// The field has this task's title to start from. Editing can start from the list
    /// (Return, Backspace), and the field mustn't open on a stale draft.
    @State private var draftLoaded = false
    @State private var hovering = false

    /// The circles of the card and of the rows share one centre line.
    private let checkCentre: CGFloat = 27

    private var isEditing: Bool { editingID == task.id }
    private var titleFont: Font { isFirst ? Theme.text(24, .semibold) : Theme.text(17, .medium) }
    /// The same fonts for the native rename field, so the text doesn't change when editing starts.
    private var titleNSFont: NSFont {
        let size: CGFloat = isFirst ? 24 : 17
        return NSFont(name: isFirst ? "AvenirNext-DemiBold" : "AvenirNext-Medium", size: size)
            ?? .systemFont(ofSize: size, weight: isFirst ? .semibold : .medium)
    }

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
        .transition(.opacity)
        .background(HoverTracker { h in withAnimation(.easeOut(duration: 0.12)) { hovering = h } })
        .contextMenu {
            Button("Edit") { beginEditing() }
            if let onMoveToTop { Button("Move to Top", action: onMoveToTop) }
            Button("Mark as Done", action: onComplete)
            Divider()
            Button("Remove", role: .destructive, action: onDelete)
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
            completeButton(size: 30)
                .padding(.leading, checkCentre - 19)
            VStack(alignment: .leading, spacing: 8) {
                UpNextLabel()
                title
            }
            .padding(.leading, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailingControl
        }
        .padding(.trailing, 12)
        .padding(.top, 17)
        .padding(.bottom, 22)
        .frame(minHeight: 102)
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 0) {
            completeButton(size: 20)
                .padding(.leading, checkCentre - 14)
            title
                .padding(.leading, 9)
                .padding(.vertical, 10)
            trailingControl
                .padding(.trailing, 6)
        }
        .frame(minHeight: 45)
        .background {
            if hovering && !isEditing && !lifted {
                SketchShape(radius: 9).fill(Theme.slip.opacity(0.7))
            }
        }
        .overlay(alignment: .bottom) {
            if showsDivider && !lifted {
                SketchRule(opacity: 0.61)
                    .padding(.leading, checkCentre + 14)
                    .offset(y: 1)
            }
        }
    }

    /// The grip while dragged. Tasks are removed by dragging them onto the eraser (the + while
    /// dragging) or from the menu, so there's no button on the row.
    private var trailingControl: some View {
        Color.clear
            .frame(width: 29, height: 29)
            .overlay {
                if lifted { SketchGlyph(kind: .grip, size: 20) }
            }
    }

    private func completeButton(size: CGFloat) -> some View {
        HoldCheck(size: size, isStruck: isStruck, title: task.title, isUpNext: isFirst,
                  onComplete: onComplete, box: size + 8, highlighted: hovering && !isStruck && !lifted)
            .help("Hold to mark as done")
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
            .background {
                if isEditing {
                    SketchShape(radius: 7, wobble: 0.4).fill(Theme.paper)
                        .overlay {
                            PencilStroke(shape: SketchShape(radius: 7, wobble: 0.4), color: Theme.accent,
                                         opacity: 1, width: 1.3)
                        }
                        .padding(.horizontal, -7)
                        .padding(.vertical, -6)
                }
            }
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
                    .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
            .contentShape(Rectangle())
            .onTapGesture { beginEditing() }
            .textPointer(!isStruck && !isEditing)
            .help("Click to edit")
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
