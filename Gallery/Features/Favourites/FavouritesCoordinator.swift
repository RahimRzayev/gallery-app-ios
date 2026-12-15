import UIKit

/// Navigation flow of the Favourites tab.
final class FavouritesCoordinator: TabCoordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    var rootViewController: UIViewController { navigationController }

    private let navigationController = UINavigationController()
    private let imageLoader: any ImageLoader
    private let favouritesStore: any FavouritesStoring & FavouritesListing & FavouriteCollectionsManaging

    init(
        imageLoader: any ImageLoader,
        favouritesStore: any FavouritesStoring & FavouritesListing & FavouriteCollectionsManaging
    ) {
        self.imageLoader = imageLoader
        self.favouritesStore = favouritesStore
    }

    func start() {
        let viewModel = FavouritesViewModel(favourites: favouritesStore, collections: favouritesStore)
        let viewController = FavouritesViewController(viewModel: viewModel, imageLoader: imageLoader)
        viewController.onSelectPhoto = { [weak self, weak viewController] id in
            guard let self, let viewController else { return }

            showDetail(ofPhotoWithID: id, among: viewModel.photos, openedFrom: viewController)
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
        among photos: [Photo],
        openedFrom favourites: FavouritesViewController
    ) {
        // A second tap can land before the first push has moved the grid away.
        guard navigationController.topViewController === favourites else { return }

        // The pages are the photos of the grid as they are now: all favourites, or one collection.
        // The grid behind follows every change; the pages do not, so a photo un-hearted on its own
        // page stays there until the person leaves.
        let pager = PhotoDetailScreen.make(
            showing: id,
            in: PhotoListSnapshot(photos: photos),
            imageLoader: imageLoader,
            favouritesStore: favouritesStore
        ) { [weak favourites] index in
            guard photos.indices.contains(index) else { return }

            favourites?.revealOnReturn(photoWithID: photos[index].id)
        }
        navigationController.pushViewController(pager, animated: true)
    }
}
