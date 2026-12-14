import UIKit

/// Navigation flow of the Favourites tab.
final class FavouritesCoordinator: TabCoordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    var rootViewController: UIViewController { navigationController }

    private let navigationController = UINavigationController()
    private let imageLoader: any ImageLoader
    private let favouritesStore: any FavouritesStoring & FavouritesListing

    init(imageLoader: any ImageLoader, favouritesStore: any FavouritesStoring & FavouritesListing) {
        self.imageLoader = imageLoader
        self.favouritesStore = favouritesStore
    }

    func start() {
        let viewModel = FavouritesViewModel(favourites: favouritesStore)
        let viewController = FavouritesViewController(viewModel: viewModel, imageLoader: imageLoader)
        navigationController.tabBarItem = UITabBarItem(
            title: viewController.title,
            image: UIImage(systemName: "heart"),
            selectedImage: UIImage(systemName: "heart.fill")
        )
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.setViewControllers([viewController], animated: false)
    }
}
