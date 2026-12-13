import UIKit

/// Navigation flow of the Favourites tab.
final class FavouritesCoordinator: TabCoordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    var rootViewController: UIViewController { navigationController }

    private let navigationController = UINavigationController()

    func start() {
        let viewController = FavouritesViewController()

        navigationController.tabBarItem = UITabBarItem(
            title: viewController.title,
            image: UIImage(systemName: "heart"),
            selectedImage: UIImage(systemName: "heart.fill")
        )
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.setViewControllers([viewController], animated: false)
    }
}
