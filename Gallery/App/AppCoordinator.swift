import UIKit

/// Root coordinator: builds the tab bar and starts one coordinator per tab.
final class AppCoordinator: Coordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    private let window: UIWindow
    private let tabBarController = UITabBarController()

    init(window: UIWindow) {
        self.window = window
    }

    func start() {
        let tabCoordinators: [any TabCoordinator] = [
            GalleryCoordinator(),
            FavouritesCoordinator()
        ]

        tabCoordinators.forEach { $0.start() }
        childCoordinators = tabCoordinators

        tabBarController.viewControllers = tabCoordinators.map(\.rootViewController)
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
    }
}
