import UIKit

/// Navigation flow of the Gallery tab.
final class GalleryCoordinator: TabCoordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    var rootViewController: UIViewController { navigationController }

    private let navigationController = UINavigationController()
    private let photoService: any PhotoService
    private let imageLoader: any ImageLoader
    private let favouritesStore: any FavouritesStoring

    init(photoService: any PhotoService, imageLoader: any ImageLoader, favouritesStore: any FavouritesStoring) {
        self.photoService = photoService
        self.imageLoader = imageLoader
        self.favouritesStore = favouritesStore
    }

    func start() {
        let viewModel = GalleryViewModel(photoService: photoService, favourites: favouritesStore)
        let viewController = GalleryViewController(viewModel: viewModel, imageLoader: imageLoader)
        viewController.onSelectPhoto = { [weak self, weak viewController] id in
            guard let self, let viewController else { return }

            showDetail(ofPhotoWithID: id, in: viewModel, openedFrom: viewController)
        }

        navigationController.tabBarItem = UITabBarItem(
            title: viewController.title,
            image: UIImage(systemName: "photo.on.rectangle"),
            selectedImage: UIImage(systemName: "photo.fill.on.rectangle.fill")
        )
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.setViewControllers([viewController], animated: false)
    }

    /// Opens the detail screen on one photo of `list`, ready to be swiped through the rest of it.
    private func showDetail(
        ofPhotoWithID id: Photo.ID,
        in list: any PhotoListSource,
        openedFrom gallery: GalleryViewController
    ) {
        // A second tap can land before the first push has moved the grid away.
        guard navigationController.topViewController === gallery else { return }

        // The grid loads its own list, also for photos reached by swiping here. A page asked for
        // this way belongs to the grid, so it still arrives when the detail screen has gone.
        let pager = PhotoDetailScreen.make(
            showing: id,
            in: list,
            imageLoader: imageLoader,
            favouritesStore: favouritesStore
        ) { [weak gallery, weak list] index in
            guard let gallery, let photos = list?.photos, photos.indices.contains(index) else { return }

            gallery.revealOnReturn(photoWithID: photos[index].id)
            gallery.loadNextPageIfNeeded(displayedIndex: index)
            // The detail screen has nowhere to say that a page failed to load.
            // Arriving at the last photo tries that page once more instead.
            if index == photos.count - 1 {
                gallery.retryNextPage()
            }
        }
        navigationController.pushViewController(pager, animated: true)
    }
}
