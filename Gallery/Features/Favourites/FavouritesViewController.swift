import Combine
import UIKit

/// The grid of favourites. It draws whatever its view model describes and reports what the person does.
final class FavouritesViewController: UIViewController {
    private enum Section {
        case photos
    }

    /// Called with the id of a photo the person tapped. Where that leads is the coordinator's decision.
    var onSelectPhoto: ((Photo.ID) -> Void)?

    private let viewModel: any FavouritesViewModeling
    private let imageLoader: any ImageLoader

    private(set) lazy var collectionView = UICollectionView(
        frame: .zero,
        collectionViewLayout: PhotoGridLayout.make(hasFooter: false)
    )
    private lazy var dataSource = makeDataSource()

    /// The data source holds ids only; the photos themselves are looked up here.
    private var photosByID: [Photo.ID: Photo] = [:]
    private var subscriptions: Set<AnyCancellable> = []
    private var returnPoint = PhotoGridReturnPoint()

    init(viewModel: any FavouritesViewModeling, imageLoader: any ImageLoader) {
        self.viewModel = viewModel
        self.imageLoader = imageLoader
        super.init(nibName: nil, bundle: nil)
        title = String(localized: "Favourites")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this screen is built in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        setUpCollectionView()
        bindViewModel()
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        returnPoint.bringIntoView(in: collectionView) { dataSource.indexPath(for: $0) }
    }

    // MARK: - Setup

    private func setUpCollectionView() {
        collectionView.backgroundColor = .systemBackground
        collectionView.delegate = self
        collectionView.dataSource = dataSource
        collectionView.alwaysBounceVertical = true
        collectionView.frame = view.bounds
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(collectionView)
    }

    private func makeDataSource() -> UICollectionViewDiffableDataSource<Section, Photo.ID> {
        let cellRegistration = UICollectionView.CellRegistration<PhotoCell, Photo> { [weak self] cell, _, photo in
            guard let self else { return }

            // No heart on the thumbnails here: every photo on this screen is a favourite.
            cell.configure(with: photo, isFavourite: false, imageLoader: imageLoader)
            // A long press is out of reach for VoiceOver, so the same action is offered to it by name.
            cell.accessibilityCustomActions = [
                UIAccessibilityCustomAction(name: Self.removeActionTitle) { [weak self] _ in
                    self?.removeFavourite(id: photo.id)
                    return true
                }
            ]
        }

        return UICollectionViewDiffableDataSource<Section, Photo.ID>(
            collectionView: collectionView
        ) { [weak self] collectionView, indexPath, id in
            guard let photo = self?.photosByID[id] else { return nil }

            return collectionView.dequeueConfiguredReusableCell(using: cellRegistration, for: indexPath, item: photo)
        }
    }

    private func bindViewModel() {
        // The view model lives on the main actor, so its values arrive on the main thread already.
        viewModel.statePublisher
            .removeDuplicates()
            .sink { [weak self] state in self?.render(state) }
            .store(in: &subscriptions)
    }

    // MARK: - Rendering

    private func render(_ state: FavouritesViewState) {
        let photos = state.photos
        photosByID = Dictionary(photos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        showPhotos(withIDs: photos.map(\.id))
        contentUnavailableConfiguration = makeContentUnavailableConfiguration(for: state)
    }

    private func showPhotos(withIDs ids: [Photo.ID]) {
        var snapshot = NSDiffableDataSourceSnapshot<Section, Photo.ID>()
        if !ids.isEmpty {
            snapshot.appendSections([.photos])
            snapshot.appendItems(ids)
        }
        // A favourite that leaves while the grid is on screen is seen leaving. Off screen there is
        // nobody to watch, and nothing to wait for.
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
    }

    /// What covers the screen while there are no favourites to show.
    private func makeContentUnavailableConfiguration(
        for state: FavouritesViewState
    ) -> UIContentUnavailableConfiguration? {
        switch state.content {
        case .photos:
            return nil
        case .loading:
            return .loading()
        case .empty:
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "heart")
            configuration.text = String(localized: "No favourites yet")
            configuration.secondaryText = String(localized: "Tap the heart on a photo to keep it here.")
            return configuration
        case .emptyCollection(let name):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "rectangle.stack")
            configuration.text = String(localized: "No photos in “\(name)”")
            return configuration
        case .unavailable(let message):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: message.symbolName)
            configuration.text = message.title
            configuration.secondaryText = message.detail
            return configuration
        }
    }

    // MARK: - Following the detail screen

    /// Notes the photo the detail screen shows, so the grid is at it when the person comes back,
    /// however far they swiped.
    func revealOnReturn(photoWithID id: Photo.ID) {
        returnPoint.shownPhoto = id
    }

    // MARK: - User actions

    private static let removeActionTitle = String(localized: "Remove from Favourites")

    /// Stops the photo being a favourite. The store runs the save, so nothing is kept or cancelled here.
    func removeFavourite(id: Photo.ID) {
        Task { [viewModel] in
            await viewModel.remove(id: id)
        }
    }
}

extension FavouritesViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return }

        returnPoint.openedPhoto = id
        onSelectPhoto?(id)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        contextMenuConfigurationForItemsAt indexPaths: [IndexPath],
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard let indexPath = indexPaths.first, let id = dataSource.itemIdentifier(for: indexPath) else { return nil }

        return UIContextMenuConfiguration(actionProvider: { [weak self] _ in
            let remove = UIAction(
                title: Self.removeActionTitle,
                image: UIImage(systemName: "heart.slash"),
                attributes: .destructive
            ) { _ in
                self?.removeFavourite(id: id)
            }
            return UIMenu(children: [remove])
        })
    }
}
