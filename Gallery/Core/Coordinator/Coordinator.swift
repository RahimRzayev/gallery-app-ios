import UIKit

/// Owns one navigation flow: it builds the screens of that flow and decides which one is shown next.
///
/// View controllers stay unaware of each other, so a screen can be reused or reordered
/// by changing its coordinator only.
@MainActor
protocol Coordinator: AnyObject {
    /// Coordinators started by this one. Holding them here keeps their flows alive.
    var childCoordinators: [any Coordinator] { get }

    /// Builds the first screen of the flow and puts it on screen.
    func start()
}

/// A coordinator whose flow lives inside one tab of the tab bar.
@MainActor
protocol TabCoordinator: Coordinator {
    /// The controller the tab bar displays for this flow.
    var rootViewController: UIViewController { get }
}
