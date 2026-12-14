import Combine
import UIKit

/// Root coordinator: builds the tab bar and starts one coordinator per tab.
final class AppCoordinator: Coordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    private let window: any RootWindow
    private let dependencies: AppDependencies
    /// One store for the whole app, so a heart tapped in one tab shows in the other.
    private let favouritesStore: FavouritesStore
    private let tabBarController = UITabBarController()
    private var subscriptions: Set<AnyCancellable> = []

    init(window: any RootWindow, dependencies: AppDependencies) {
        self.window = window
        self.dependencies = dependencies
        favouritesStore = FavouritesStore(
            repository: dependencies.favouritesRepository,
            imageKeeper: dependencies.imageKeeper
        )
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
            FavouritesCoordinator(imageLoader: dependencies.imageLoader, favouritesStore: favouritesStore)
        ]

        tabCoordinators.forEach { $0.start() }
        childCoordinators = tabCoordinators

        tabBarController.viewControllers = tabCoordinators.map(\.rootViewController)
        window.rootViewController = tabBarController
        window.makeKeyAndVisible()

        // Shown from here and not from the screen with the heart: the save can fail after that screen has gone.
        favouritesStore.failures
            .sink { [weak self] message in self?.showAlert(for: message) }
            .store(in: &subscriptions)
    }

    private func showAlert(for message: ErrorMessage) {
        var topViewController: UIViewController = tabBarController
        while let presented = topViewController.presentedViewController {
            topViewController = presented
        }
        // One alert at a time: a second failure while one is on screen says nothing new.
        guard !(topViewController is UIAlertController) else { return }

        topViewController.present(UIAlertController(message: message), animated: true)
    }
}
