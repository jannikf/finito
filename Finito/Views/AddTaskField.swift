import SwiftUI
import UIKit

/// The "Add a task" field. Backed by UITextField so Return adds the task
/// *without* dismissing the keyboard, letting you add several in one pass.
struct AddTaskField: UIViewRepresentable {
    var placeholder = String(localized: "Add a task")
    var font: UIFont = UIFont(name: "AvenirNext-Medium", size: 17) ?? .preferredFont(forTextStyle: .body)
    /// The field is done. `committed` says whether the text in it was just added as a task.
    var onClose: (_ committed: Bool) -> Void
    /// Backspace with nothing typed.
    var onBackspaceEmpty: (() -> Void)? = nil
    /// Whether anything is typed, as it changes.
    var onTyped: ((Bool) -> Void)? = nil
    var onSubmit: (String) -> Void

    /// Takes the keyboard as soon as it is on screen, so it can appear mid-animation.
    final class FocusingTextField: UITextField {
        var focusWhenShown = true
        var onBackspaceEmpty: (() -> Void)?

        override func deleteBackward() {
            if (text ?? "").isEmpty { onBackspaceEmpty?() }
            super.deleteBackward()
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, focusWhenShown else { return }
            focusWhenShown = false
            DispatchQueue.main.async { [weak self] in _ = self?.becomeFirstResponder() }
        }
    }

    func makeUIView(context: Context) -> UITextField {
        let field = FocusingTextField()
        field.onBackspaceEmpty = onBackspaceEmpty
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        field.returnKeyType = .default
        field.autocapitalizationType = .sentences
        field.clearButtonMode = .never
        field.enablesReturnKeyAutomatically = false
        field.font = font
        field.adjustsFontForContentSizeCategory = true
        field.attributedPlaceholder = styledPlaceholder
        field.textColor = UIColor(Theme.ink)
        field.tintColor = UIColor(Theme.accent)
        field.accessibilityIdentifier = "addTaskField"
        // Once typing starts the placeholder is gone; the label still says what the field is.
        field.accessibilityLabel = String(localized: "New task")
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        (uiView as? FocusingTextField)?.onBackspaceEmpty = onBackspaceEmpty
        if uiView.font != font {
            uiView.font = font
            uiView.attributedPlaceholder = styledPlaceholder
        }
        context.coordinator.onSubmit = onSubmit
        context.coordinator.onClose = onClose
        context.coordinator.onTyped = onTyped
    }

    /// In the field's own font, so "New task" sits where the typed words will.
    private var styledPlaceholder: NSAttributedString {
        NSAttributedString(string: placeholder, attributes: [.font: font, .foregroundColor: UIColor.placeholderText])
    }

    /// One line of the font, as tall as the title the row turns into, whether the field is
    /// empty or not. UIKit's own measure was shorter while empty (so the row grew with the
    /// first letter) and taller than the title with text (so the words moved up on saving).
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        let font = uiView.font ?? self.font
        return CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width, height: font.lineHeight)
    }

    func makeCoordinator() -> Coordinator { Coordinator(onSubmit: onSubmit, onClose: onClose) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var onSubmit: (String) -> Void
        var onClose: (Bool) -> Void
        var onTyped: ((Bool) -> Void)?
        private var typed = false

        @objc func changed(_ field: UITextField) { report(field) }

        private func report(_ field: UITextField) {
            let now = !(field.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            guard now != typed else { return }
            typed = now
            onTyped?(now)
        }

        init(onSubmit: @escaping (String) -> Void, onClose: @escaping (Bool) -> Void) {
            self.onSubmit = onSubmit
            self.onClose = onClose
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            // Tapping away keeps what was typed; an empty field just goes away.
            let text = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                onSubmit(text)
                textField.text = ""
            }
            report(textField)
            onClose(!text.isEmpty)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            let text = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                // Letting go of the keyboard closes the row (`textFieldDidEndEditing`). Closed
                // first, the list deleted the row while its field still had the keyboard,
                // and UIKit aborts on that.
                if !textField.resignFirstResponder() { onClose(false) }
            } else {
                onSubmit(text)
                textField.text = ""
            }
            report(textField)
            return false // keep the keyboard up
        }
    }
}
