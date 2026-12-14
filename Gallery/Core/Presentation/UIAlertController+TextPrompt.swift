import UIKit

extension UIAlertController {
    /// An alert that asks for one line of text, such as the name of a collection.
    ///
    /// The confirming button works only while the field holds more than blank space.
    /// - Parameters:
    ///   - text: What the field starts with.
    ///   - onDone: Called with the text when the person confirms.
    static func textPrompt(
        title: String,
        text: String = "",
        placeholder: String,
        confirmTitle: String,
        onDone: @escaping (String) -> Void
    ) -> UIAlertController {
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        let confirm = UIAlertAction(title: confirmTitle, style: .default) { [weak alert] _ in
            onDone(alert?.textFields?.first?.text ?? "")
        }
        confirm.isEnabled = !text.isBlank

        alert.addTextField { field in
            field.text = text
            field.placeholder = placeholder
            field.autocapitalizationType = .words
            field.clearButtonMode = .whileEditing
            field.addAction(
                UIAction { [weak confirm] action in
                    confirm?.isEnabled = !((action.sender as? UITextField)?.text ?? "").isBlank
                },
                for: .editingChanged
            )
        }
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        alert.addAction(confirm)
        alert.preferredAction = confirm
        return alert
    }
}

private extension String {
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
