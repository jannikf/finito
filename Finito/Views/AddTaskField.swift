import SwiftUI
import UIKit

/// The "Add a task" field. Backed by UITextField so Return adds the task
/// *without* dismissing the keyboard, letting you add several in one pass.
struct AddTaskField: UIViewRepresentable {
    var placeholder = "Add a task"
    var font: UIFont = UIFont(name: "AvenirNext-Medium", size: 17) ?? .preferredFont(forTextStyle: .body)
    /// The field is done. `committed` says whether the text in it was just added as a task.
    var onClose: (_ committed: Bool) -> Void
    var onSubmit: (String) -> Void

    /// Takes the keyboard as soon as it is on screen, so it can appear mid-animation.
    final class FocusingTextField: UITextField {
        var focusWhenShown = true
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, focusWhenShown else { return }
            focusWhenShown = false
            DispatchQueue.main.async { [weak self] in _ = self?.becomeFirstResponder() }
        }
    }

    func makeUIView(context: Context) -> UITextField {
        let field = FocusingTextField()
        field.delegate = context.coordinator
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
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.font != font {
            uiView.font = font
            uiView.attributedPlaceholder = styledPlaceholder
        }
        context.coordinator.onSubmit = onSubmit
        context.coordinator.onClose = onClose
    }

    /// In the field's own font, so "New task" sits where the typed words will.
    private var styledPlaceholder: NSAttributedString {
        NSAttributedString(string: placeholder, attributes: [.font: font, .foregroundColor: UIColor.placeholderText])
    }

    /// One height whether empty or not: UIKit measures an empty field by its placeholder,
    /// a little shorter, so the row grew as the first letter went in.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        let saved = uiView.text
        if saved?.isEmpty ?? true { uiView.text = "Hg" }
        let height = uiView.intrinsicContentSize.height
        uiView.text = saved
        return CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width, height: height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(onSubmit: onSubmit, onClose: onClose) }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var onSubmit: (String) -> Void
        var onClose: (Bool) -> Void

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
            onClose(!text.isEmpty)
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            let text = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty {
                onClose(false)
                textField.resignFirstResponder()
            } else {
                onSubmit(text)
                textField.text = ""
            }
            return false // keep the keyboard up
        }
    }
}
