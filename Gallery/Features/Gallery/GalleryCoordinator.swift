import UIKit

/// Navigation flow of the Gallery tab.
final class GalleryCoordinator: TabCoordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    var rootViewController: UIViewController { navigationController }

    private let navigationController = UINavigationController()
    private let photoService: any PhotoService
    private let imageLoader: any ImageLoader

    init(photoService: any PhotoService, imageLoader: any ImageLoader) {
        self.photoService = photoService
        self.imageLoader = imageLoader
    }

    func start() {
        let viewController = GalleryViewController(
            viewModel: GalleryViewModel(photoService: photoService),
            imageLoader: imageLoader
        )

        navigationController.tabBarItem = UITabBarItem(
            title: viewController.title,
            image: UIImage(systemName: "photo.on.rectangle"),
            selectedImage: UIImage(systemName: "photo.fill.on.rectangle.fill")
        )
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.setViewControllers([viewController], animated: false)
    }
}
