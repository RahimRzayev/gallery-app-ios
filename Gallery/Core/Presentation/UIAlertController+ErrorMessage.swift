import UIKit

extension UIAlertController {
    /// An alert that says what went wrong and can only be dismissed.
    convenience init(message: ErrorMessage) {
        self.init(title: message.title, message: message.detail, preferredStyle: .alert)
        addAction(UIAlertAction(title: String(localized: "OK"), style: .default))
    }
}
