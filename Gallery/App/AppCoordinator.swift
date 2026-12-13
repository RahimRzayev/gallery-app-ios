import UIKit

/// Root coordinator: builds the tab bar and starts one coordinator per tab.
final class AppCoordinator: Coordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    private let window: any RootWindow
    private let dependencies: AppDependencies
    private let tabBarController = UITabBarController()

    init(window: any RootWindow, dependencies: AppDependencies) {
        self.window = window
        self.dependencies = dependencies
    }

    func start() {
        let tabCoordinators: [any TabCoordinator] = [
            GalleryCoordinator(photoService: dependencies.photoService, imageLoader: dependencies.imageLoader),
            FavouritesCoordinator()
        ]

        tabCoordinators.forEach { $0.start() }
        childCoordinators = tabCoordinators

        tabBarController.viewControllers = tabCoordinators.map(\.rootViewController)
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
    }
}
