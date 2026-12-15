import UIKit

/// Navigation flow of the Gallery tab.
final class GalleryCoordinator: TabCoordinator {
    private(set) var childCoordinators: [any Coordinator] = []

    var rootViewController: UIViewController { navigationController }

    private let navigationController = UINavigationController()
    private let photoService: any PhotoService & PhotoSearchService
    private let imageLoader: any ImageLoader
    private let favouritesStore: any FavouritesStoring

    init(
        photoService: any PhotoService & PhotoSearchService,
        imageLoader: any ImageLoader,
        favouritesStore: any FavouritesStoring
    ) {
        self.photoService = photoService
        self.imageLoader = imageLoader
        self.favouritesStore = favouritesStore
    }

    func start() {
        let viewController = makeGallery(showing: .feed, from: photoService)
        viewController.onSearch = { [weak self, weak viewController] query in
            guard let self, let viewController else { return }

            showSearchResults(for: query, openedFrom: viewController)
        }

        navigationController.tabBarItem = UITabBarItem(
            title: viewController.title,
            image: UIImage(systemName: "photo.on.rectangle"),
            selectedImage: UIImage(systemName: "photo.fill.on.rectangle.fill")
        )
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.setViewControllers([viewController], animated: false)
    }

    /// Builds a grid over the photos of `service`. A tap on one of them opens the detail screen.
    private func makeGallery(
        showing kind: GalleryViewController.Kind,
        from service: any PhotoService
    ) -> GalleryViewController {
        let viewModel = GalleryViewModel(photoService: service, favourites: favouritesStore)
        let viewController = GalleryViewController(viewModel: viewModel, imageLoader: imageLoader, kind: kind)
        viewController.onSelectPhoto = { [weak self, weak viewController] id in
            guard let self, let viewController else { return }

            showDetail(ofPhotoWithID: id, in: viewModel, openedFrom: viewController)
        }
        return viewController
    }

    /// Opens a grid of the photos found for `query`, on top of the feed.
    ///
    /// It is a gallery like the first one over another list, so it loads page by page, refreshes and
    /// opens the detail screen the same way. The feed underneath stays as it is: going back costs no request.
    private func showSearchResults(for query: String, openedFrom gallery: GalleryViewController) {
        // A second "Search" can land before the first push has moved the grid away.
        guard navigationController.topViewController === gallery else { return }

        let results = makeGallery(
            showing: .searchResults(query: query),
            from: PhotoSearchFeed(query: query, service: photoService)
        )
        navigationController.pushViewController(results, animated: true)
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
