import UIKit

/// Root coordinator: builds the tab bar and starts one coordinator per tab.
final class AppCoordinator: Coordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    private let window: any RootWindow
    private let dependencies: AppDependencies
    /// One store for the whole app, so a heart tapped in one tab shows in the other.
    private let favouritesStore: any FavouritesStoring
    private let tabBarController = UITabBarController()

    init(window: any RootWindow, dependencies: AppDependencies) {
        self.window = window
        self.dependencies = dependencies
        favouritesStore = FavouritesStore(repository: dependencies.favouritesRepository)
    }

    func start() {
        // The store runs the load itself; this task only asks for it, so there is nothing to keep or cancel.
        Task { [favouritesStore] in
            await favouritesStore.load()
        }

        let tabCoordinators: [any TabCoordinator] = [
            GalleryCoordinator(
                photoService: dependencies.photoService,
                imageLoader: dependencies.imageLoader,
                favouritesStore: favouritesStore
            ),
            FavouritesCoordinator()
        ]

        tabCoordinators.forEach { $0.start() }
        childCoordinators = tabCoordinators

        tabBarController.viewControllers = tabCoordinators.map(\.rootViewController)
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()
    }
}
