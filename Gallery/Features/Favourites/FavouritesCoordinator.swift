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
        viewController.onSelectPhoto = { [weak self, weak viewController] id in
            guard let self, let viewController else { return }

            showDetail(ofPhotoWithID: id, in: viewModel, openedFrom: viewController)
        }

        navigationController.tabBarItem = UITabBarItem(
            title: viewController.title,
            image: UIImage(systemName: "heart"),
            selectedImage: UIImage(systemName: "heart.fill")
        )
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.setViewControllers([viewController], animated: false)
    }

    /// Opens the detail screen on one favourite, ready to be swiped through the others.
    private func showDetail(
        ofPhotoWithID id: Photo.ID,
        in list: any PhotoListSource,
        openedFrom favourites: FavouritesViewController
    ) {
        // A second tap can land before the first push has moved the grid away.
        guard navigationController.topViewController === favourites else { return }

        // The pages are the favourites as they are now. The grid behind follows every change;
        // the pages do not, so a photo un-hearted on its own page stays there until the person leaves.
        let pager = PhotoDetailScreen.make(
            showing: id,
            in: PhotoListSnapshot(photos: list.photos),
            imageLoader: imageLoader,
            favouritesStore: favouritesStore
        )
        navigationController.pushViewController(pager, animated: true)
    }
}
