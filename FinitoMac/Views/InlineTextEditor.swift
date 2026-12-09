import AppKit
import SwiftUI

/// The rename field for a task title. A native text field so that:
/// - the caret lands at the end the moment the field gains focus, instead of macOS
///   first selecting all the text (no selection is ever drawn);
/// - the text draws with no insets, so it sits exactly where the title's text was.
struct InlineTextEditor: NSViewRepresentable {
    @Binding var text: String
    let font: NSFont
    var onCommit: () -> Void
    var onCancel: () -> Void
    /// Return opens a new task under this one, as a new line does in a note. Without it,
    /// Return just commits.
    var onReturn: (() -> Void)? = nil
    /// Backspace in an empty field: the task goes and the one above is edited.
    var onBackspaceEmpty: (() -> Void)? = nil

    func makeNSView(context: Context) -> CaretAtEndTextField {
        let field = CaretAtEndTextField()
        field.cell = FlushTextFieldCell(textCell: text)
        field.isEditable = true
        field.isSelectable = true
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = font
        field.textColor = NSColor(Theme.ink)
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.cell?.usesSingleLineMode = true
        field.placeholderString = String(localized: "Task")
        field.setAccessibilityLabel(String(localized: "Task"))
        field.delegate = context.coordinator
        field.stringValue = text
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: CaretAtEndTextField, context: Context) {
        context.coordinator.parent = self
        if field.font != font { field.font = font }
        if field.currentEditor() == nil, field.stringValue != text { field.stringValue = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: InlineTextEditor
        private var finished = false

        init(parent: InlineTextEditor) { self.parent = parent }

        func controlTextDidChange(_ note: Notification) {
            guard let field = note.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                if let onReturn = parent.onReturn {
                    // The list moves the editing on to the new row; this field leaves with it.
                    parent.text = control.stringValue
                    finished = true
                    onReturn()
                } else {
                    finish(commit: true)
                }
                return true
            case #selector(NSResponder.deleteBackward(_:)):
                guard control.stringValue.isEmpty, let onBackspaceEmpty = parent.onBackspaceEmpty else { return false }
                finished = true
                onBackspaceEmpty()
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                finish(commit: false)
                return true
            default:
                return false
            }
        }

        /// Focus moved elsewhere (a click outside, the panel closing): keep the edit.
        func controlTextDidEndEditing(_ note: Notification) {
            finish(commit: true)
        }

        private func finish(commit: Bool) {
            guard !finished else { return }
            finished = true
            if commit { parent.onCommit() } else { parent.onCancel() }
        }
    }
}

final class CaretAtEndTextField: NSTextField {
    /// Take focus as soon as the field is on screen, in the same pass as its first
    /// layout, so it never appears unfocused or with the text selected.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window, window.firstResponder !== currentEditor() else { return }
        window.makeFirstResponder(self)
    }

}

/// A text cell with no inner padding, so the field's text lines up with a SwiftUI
/// `Text` of the same font, and whose editing starts with the caret at the end.
final class FlushTextFieldCell: NSTextFieldCell {
    override func drawingRect(forBounds rect: NSRect) -> NSRect { rect }
    override func titleRect(forBounds rect: NSRect) -> NSRect { rect }

    /// AppKit calls this when the field gains focus, asking to select the whole text.
    /// Start with an empty selection at the end instead, so nothing is ever highlighted.
    override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText,
                         delegate: Any?, start selStart: Int, length selLength: Int) {
        let end = (stringValue as NSString).length
        super.select(withFrame: drawingRect(forBounds: rect), in: controlView, editor: textObj,
                     delegate: delegate, start: end, length: 0)
    }

    override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText,
                       delegate: Any?, event: NSEvent?) {
        super.edit(withFrame: drawingRect(forBounds: rect), in: controlView, editor: textObj,
                   delegate: delegate, event: event)
    }
}
