import UIKit

extension UIAlertController {
    /// An alert that says what went wrong and can only be dismissed.
    convenience init(message: ErrorMessage) {
        self.init(title: message.title, message: message.detail, preferredStyle: .alert)
        addAction(UIAlertAction(title: String(localized: "OK"), style: .default))
    }
}

extension UIViewController {
    /// Shows `message` as an alert on top of whatever is on screen above this view controller.
    ///
    /// One alert at a time: a second failure while one is on screen says nothing new.
    func showAlert(for message: ErrorMessage) {
        var topViewController: UIViewController = self
        while let presented = topViewController.presentedViewController {
            topViewController = presented
        }
        guard !(topViewController is UIAlertController) else { return }

        topViewController.present(UIAlertController(message: message), animated: true)
    }
}
