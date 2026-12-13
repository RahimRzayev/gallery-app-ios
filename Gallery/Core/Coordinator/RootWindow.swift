import UIKit

/// The part of `UIWindow` the root coordinator needs: somewhere to put the first screen.
///
/// Depending on this instead of `UIWindow` lets tests check the root flow without creating a real window.
@MainActor
protocol RootWindow: AnyObject {
    var rootViewController: UIViewController? { get set }
    func makeKeyAndVisible()
}

extension UIWindow: RootWindow {}
