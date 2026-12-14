import Combine
import UIKit

/// The photo grid. It draws whatever its view model describes and reports what the user does.
final class GalleryViewController: UIViewController {
    private enum Section {
        case photos
    }

    /// What a grid shows: the feed, or the photos found for some words.
    enum Kind: Equatable {
        case feed
        case searchResults(query: String)
    }

    /// Called with the id of a photo the person tapped. Where that leads is the coordinator's decision.
    var onSelectPhoto: ((Photo.ID) -> Void)?
    /// Called with the words the person searched for, without the space around them.
    var onSearch: ((String) -> Void)?

    private let viewModel: any GalleryViewModeling
    private let imageLoader: any ImageLoader
    private let kind: Kind

    private(set) lazy var collectionView = UICollectionView(
        frame: .zero,
        collectionViewLayout: PhotoGridLayout.make(hasFooter: true)
    )
    private lazy var dataSource = makeDataSource()
    private let refreshControl = UIRefreshControl()

    /// The data source holds ids only; the photos themselves are looked up here.
    private var photosByID: [Photo.ID: Photo] = [:]
    private var favouriteIDs: Set<Photo.ID> = []
    private var nextPageState = GalleryViewState.NextPage.idle
    private var subscriptions: Set<AnyCancellable> = []
    private var returnPoint = PhotoGridReturnPoint()
    /// Loads this screen started that have not finished yet.
    private var runningLoads: [UUID: Task<Void, Never>] = [:]

    init(viewModel: any GalleryViewModeling, imageLoader: any ImageLoader, kind: Kind = .feed) {
        self.viewModel = viewModel
        self.imageLoader = imageLoader
        self.kind = kind
        super.init(nibName: nil, bundle: nil)

        switch kind {
        case .feed:
            title = String(localized: "Gallery")
        case .searchResults(let query):
            title = query
            // The words are a caption for the results, not the name of a place in the app.
            navigationItem.largeTitleDisplayMode = .never
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable: this screen is built in code")
    }

    deinit {
        // Cancelled when the screen goes away for good, not each time it is covered: a load started
        // just before another screen comes on top should still finish.
        runningLoads.values.forEach { $0.cancel() }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        setUpCollectionView()
        if kind == .feed {
            setUpSearch()
        }
        bindViewModel()
        loadFirstPage()
    }

    /// Whether the screen has been on screen before.
    private var hasAppeared = false

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        if kind == .feed, !hasAppeared {
            hasAppeared = true
            // With the search field held in place the bar opens in its small form, although the
            // list is at its top. Sizing it again brings out the large title.
            navigationController?.navigationBar.sizeToFit()
        }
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

        refreshControl.addAction(UIAction { [weak self] _ in self?.refresh() }, for: .valueChanged)
        collectionView.refreshControl = refreshControl
    }

    private func setUpSearch() {
        let searchController = UISearchController(searchResultsController: nil)
        // The results get a screen of their own, so there is nothing to dim this one for.
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = String(localized: "Search photos")
        searchController.searchBar.delegate = self
        navigationItem.searchController = searchController
        // Always in sight: a field that only shows after a pull down is a field few people find.
        navigationItem.hidesSearchBarWhenScrolling = false
        // The search field belongs to this screen: a screen pushed on top covers it.
        definesPresentationContext = true
    }

    private func makeDataSource() -> UICollectionViewDiffableDataSource<Section, Photo.ID> {
        let cellRegistration = UICollectionView.CellRegistration<PhotoCell, Photo> { [weak self] cell, _, photo in
            guard let self else { return }

            cell.configure(with: photo, isFavourite: favouriteIDs.contains(photo.id), imageLoader: imageLoader)
        }
        let footerRegistration = UICollectionView.SupplementaryRegistration<GalleryFooterView>(
            elementKind: UICollectionView.elementKindSectionFooter
        ) { [weak self] footer, _, _ in
            guard let self else { return }

            footer.show(nextPageState)
            footer.onRetry = { [weak self] in self?.retryNextPage() }
        }

        let dataSource = UICollectionViewDiffableDataSource<Section, Photo.ID>(
            collectionView: collectionView
        ) { [weak self] collectionView, indexPath, id in
            guard let photo = self?.photosByID[id] else { return nil }

            return collectionView.dequeueConfiguredReusableCell(using: cellRegistration, for: indexPath, item: photo)
        }
        dataSource.supplementaryViewProvider = { collectionView, _, indexPath in
            collectionView.dequeueConfiguredReusableSupplementary(using: footerRegistration, for: indexPath)
        }
        return dataSource
    }

    private func bindViewModel() {
        // The view model lives on the main actor, so its values arrive on the main thread already.
        viewModel.statePublisher
            .removeDuplicates()
            .sink { [weak self] state in self?.render(state) }
            .store(in: &subscriptions)

        viewModel.refreshFailures
            .sink { [weak self] message in self?.showAlert(for: message) }
            .store(in: &subscriptions)
    }

    // MARK: - Rendering

    private func render(_ state: GalleryViewState) {
        let photos = state.photos
        photosByID = Dictionary(photos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        nextPageState = state.nextPage
        let changedHearts = favouriteIDs.symmetricDifference(state.favouriteIDs)
        favouriteIDs = state.favouriteIDs

        showPhotos(withIDs: photos.map(\.id))
        redrawHearts(ofPhotosWithIDs: changedHearts)
        visibleFooter?.show(state.nextPage)
        contentUnavailableConfiguration = makeContentUnavailableConfiguration(for: state.content)
    }

    private func showPhotos(withIDs ids: [Photo.ID]) {
        let current = dataSource.snapshot()
        guard current.itemIdentifiers != ids else { return }

        var snapshot = NSDiffableDataSourceSnapshot<Section, Photo.ID>()
        if !ids.isEmpty {
            snapshot.appendSections([.photos])
            snapshot.appendItems(ids)
        }

        if current.numberOfItems == 0 {
            // Nothing on screen to animate from: skip the diff.
            dataSource.applySnapshotUsingReloadData(snapshot)
        } else {
            dataSource.apply(snapshot, animatingDifferences: false)
        }
    }

    /// Has the cells of these photos configured again. The list itself stays as it is.
    private func redrawHearts(ofPhotosWithIDs ids: Set<Photo.ID>) {
        var snapshot = dataSource.snapshot()
        // Favourites from earlier days are mostly not in the feed, and the data source rejects an id it does not hold.
        let shown = snapshot.itemIdentifiers.filter(ids.contains)
        guard !shown.isEmpty else { return }

        snapshot.reconfigureItems(shown)
        dataSource.apply(snapshot, animatingDifferences: false)
    }

    private var visibleFooter: GalleryFooterView? {
        collectionView.supplementaryView(
            forElementKind: UICollectionView.elementKindSectionFooter,
            at: IndexPath(item: 0, section: 0)
        ) as? GalleryFooterView
    }

    /// What covers the screen while there are no photos to show.
    private func makeContentUnavailableConfiguration(
        for content: GalleryViewState.Content
    ) -> UIContentUnavailableConfiguration? {
        switch content {
        case .photos:
            return nil
        case .loading:
            return .loading()
        case .empty:
            return makeEmptyConfiguration()
        case .failed(let message):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: message.symbolName)
            configuration.text = message.title
            configuration.secondaryText = message.detail
            addButton(titled: String(localized: "Try Again"), to: &configuration)
            return configuration
        }
    }

    private func makeEmptyConfiguration() -> UIContentUnavailableConfiguration {
        switch kind {
        case .feed:
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "photo.on.rectangle.angled")
            configuration.text = String(localized: "No photos yet")
            configuration.secondaryText = String(localized: "Unsplash has nothing to show right now.")
            addButton(titled: String(localized: "Reload"), to: &configuration)
            return configuration
        case .searchResults(let query):
            // No button: asking again for the same words would find the same nothing.
            var configuration = UIContentUnavailableConfiguration.search()
            configuration.text = String(localized: "No results for “\(query)”")
            configuration.secondaryText = String(localized: "Check the spelling or try other words.")
            return configuration
        }
    }

    private func addButton(titled title: String, to configuration: inout UIContentUnavailableConfiguration) {
        var button = UIButton.Configuration.bordered()
        button.title = title
        configuration.button = button
        configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.loadFirstPage() }
    }

    // MARK: - Following the detail screen

    /// Notes the photo the detail screen shows, so the grid is at it when the person comes back,
    /// however far they swiped.
    func revealOnReturn(photoWithID id: Photo.ID) {
        returnPoint.shownPhoto = id
    }

    // MARK: - User actions

    /// Loads the next page when the photo at `displayedIndex` is near the end of the list.
    ///
    /// Also called for photos shown on the detail screen: this screen owns every load of its list,
    /// so a page asked for from there still arrives when the detail screen has gone.
    func loadNextPageIfNeeded(displayedIndex: Int) {
        startLoad { await $0.loadNextPageIfNeeded(displayedIndex: displayedIndex) }
    }

    private func loadFirstPage() {
        startLoad { await $0.loadFirstPage() }
    }

    private func refresh() {
        startLoad { [weak self] viewModel in
            await viewModel.refresh()
            self?.refreshControl.endRefreshing()
        }
    }

    /// Loads the next page again if its last load failed. Also called from the detail screen,
    /// which has no footer to show the failure in.
    func retryNextPage() {
        startLoad { await $0.retryNextPage() }
    }

    /// Runs `load` in a task this screen keeps hold of, so it can be cancelled when the screen goes away.
    private func startLoad(_ load: @escaping @MainActor (any GalleryViewModeling) async -> Void) {
        let id = UUID()
        runningLoads[id] = Task { [viewModel, weak self] in
            await load(viewModel)
            self?.runningLoads[id] = nil
        }
    }
}

extension GalleryViewController: UICollectionViewDelegate {
    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        loadNextPageIfNeeded(displayedIndex: indexPath.item)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard let id = dataSource.itemIdentifier(for: indexPath) else { return }

        returnPoint.openedPhoto = id
        onSelectPhoto?(id)
    }
}

extension GalleryViewController: UISearchBarDelegate {
    /// A search starts when the person asks for it, not with every letter: each search is a request,
    /// and the demo key allows 50 an hour.
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        let query = (searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }

        searchBar.resignFirstResponder()
        onSearch?(query)
    }
}
