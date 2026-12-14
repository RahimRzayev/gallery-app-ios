import Combine
import UIKit

/// The grid of favourites. It draws whatever its view model describes and reports what the person does.
final class FavouritesViewController: UIViewController {
    private enum Section {
        case photos
    }

    /// Called with the id of a photo the person tapped. Where that leads is the coordinator's decision.
    var onSelectPhoto: ((Photo.ID) -> Void)?

    let viewModel: any FavouritesViewModeling
    private let imageLoader: any ImageLoader

    private(set) lazy var collectionView = UICollectionView(
        frame: .zero,
        collectionViewLayout: PhotoGridLayout.make(hasHeader: true, hasFooter: false)
    )
    private lazy var dataSource = makeDataSource()

    /// The row of collections as last drawn. `nil` while there are no favourites to sort.
    private(set) var collectionsBar: FavouriteCollectionsBar?
    /// The row itself, once the grid has asked for it.
    private(set) weak var chipsView: CollectionChipsView?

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
            // A long press is out of reach for VoiceOver, so the same actions are offered to it by name.
            cell.accessibilityCustomActions = accessibilityActions(forPhotoWithID: photo.id)
        }
        let chipsRegistration = UICollectionView.SupplementaryRegistration<CollectionChipsView>(
            elementKind: UICollectionView.elementKindSectionHeader
        ) { [weak self] chips, _, _ in
            self?.setUp(chips)
        }

        let dataSource = UICollectionViewDiffableDataSource<Section, Photo.ID>(
            collectionView: collectionView
        ) { [weak self] collectionView, indexPath, id in
            guard let photo = self?.photosByID[id] else { return nil }

            return collectionView.dequeueConfiguredReusableCell(using: cellRegistration, for: indexPath, item: photo)
        }
        dataSource.supplementaryViewProvider = { collectionView, _, indexPath in
            collectionView.dequeueConfiguredReusableSupplementary(using: chipsRegistration, for: indexPath)
        }
        return dataSource
    }

    private func setUp(_ chips: CollectionChipsView) {
        chips.onSelect = { [weak self] id in self?.viewModel.selectCollection(id: id) }
        chips.onAdd = { [weak self] in self?.askForNewCollection() }
        chips.onRename = { [weak self] collection in self?.askForNewName(of: collection) }
        chips.onDelete = { [weak self] collection in self?.confirmDeleting(collection) }
        if let collectionsBar {
            chips.show(collectionsBar)
        }
        chipsView = chips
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
        let collectionsChanged = state.collectionsBar != collectionsBar
        collectionsBar = state.collectionsBar

        showPhotos(withIDs: photos.map(\.id), refreshingCells: collectionsChanged)
        if collectionsChanged, let collectionsBar {
            chipsView?.show(collectionsBar)
        }
        contentUnavailableConfiguration = makeContentUnavailableConfiguration(for: state.content)
        collectionView.backgroundView = makeBackgroundView(for: state.content)
    }

    /// - Parameter refreshingCells: Whether the cells already shown are to be set up again:
    ///   what a cell offers VoiceOver depends on the collections.
    private func showPhotos(withIDs ids: [Photo.ID], refreshingCells: Bool) {
        var snapshot = NSDiffableDataSourceSnapshot<Section, Photo.ID>()
        // The row of collections is the header of the photos. It is there whenever there are
        // favourites to sort, also over a collection with nothing in it yet.
        if collectionsBar != nil {
            snapshot.appendSections([.photos])
            snapshot.appendItems(ids)
            if refreshingCells {
                let shown = Set(dataSource.snapshot().itemIdentifiers)
                snapshot.reconfigureItems(ids.filter(shown.contains))
            }
        }
        // A favourite that leaves while the grid is on screen is seen leaving. Off screen there is
        // nobody to watch, and nothing to wait for.
        dataSource.apply(snapshot, animatingDifferences: view.window != nil)
    }

    /// What lies behind the grid while the chosen collection has no photos. Behind, not over it:
    /// the row of collections stays in reach, or there would be no way out of an empty collection.
    private func makeBackgroundView(for content: FavouritesViewState.Content) -> UIView? {
        guard case .emptyCollection(let name) = content else { return nil }

        var configuration = UIContentUnavailableConfiguration.empty()
        configuration.image = UIImage(systemName: "rectangle.stack")
        configuration.text = String(localized: "No photos in “\(name)”")
        configuration.secondaryText = String(localized: "Under “All”, touch and hold a photo to add it here.")
        return UIContentUnavailableView(configuration: configuration)
    }

    /// What covers the screen while there are no favourites to show.
    private func makeContentUnavailableConfiguration(
        for content: FavouritesViewState.Content
    ) -> UIContentUnavailableConfiguration? {
        switch content {
        case .photos, .emptyCollection:
            return nil
        case .loading:
            return .loading()
        case .empty:
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "heart")
            configuration.text = String(localized: "No favourites yet")
            configuration.secondaryText = String(localized: "Tap the heart on a photo to keep it here.")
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

    static let removeActionTitle = String(localized: "Remove from Favourites")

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
            self?.makeMenu(forPhotoWithID: id)
        })
    }
}
