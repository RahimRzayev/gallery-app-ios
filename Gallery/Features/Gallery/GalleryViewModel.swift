import Combine

/// Loads the photo feed page by page and describes what the gallery screen should show.
///
/// A load whose task was cancelled is never shown as a failure: whoever cancelled it stopped waiting
/// for the answer. The screen goes back to what it showed before the load.
@MainActor
final class GalleryViewModel: GalleryViewModeling, PhotoListSource {
    /// The next page is asked for once a photo this close to the end of the list is shown.
    static let nextPageThreshold = 10
    /// After this many pages in a row with nothing new, the feed is treated as finished.
    /// Every page costs a request, and a feed that only repeats itself would be asked forever.
    static let maxPagesOfRepeats = 3

    @Published private(set) var state = GalleryViewState()

    var statePublisher: AnyPublisher<GalleryViewState, Never> { $state.eraseToAnyPublisher() }
    var refreshFailures: AnyPublisher<ErrorMessage, Never> { refreshFailureSubject.eraseToAnyPublisher() }

    private let refreshFailureSubject = PassthroughSubject<ErrorMessage, Never>()
    private let photoService: any PhotoService
    private var nextPageNumber = 1
    /// The number of the first-page load started last, so a load overtaken by a later one can be recognised.
    private var latestFirstPageLoad = 0
    /// What the screen showed before a load of the first page replaced it with the loading state.
    private var contentBeforeLoading = GalleryViewState.Content.loading
    /// Goes up each time the list is replaced, so a page requested for an earlier list can be recognised.
    private var listGeneration = 0
    /// Ids already in the list. The feed shifts while it is being read, so a later page can repeat a photo.
    private var shownIDs: Set<Photo.ID> = []
    private var favouritesSubscription: AnyCancellable?

    init(photoService: any PhotoService, favourites: any FavouritesStoring) {
        self.photoService = photoService

        favouritesSubscription = favourites.favouriteIDsPublisher.sink { [weak self] ids in
            guard let self, state.favouriteIDs != ids else { return }

            state.favouriteIDs = ids
        }
    }

    func loadFirstPage() async {
        if state.content != .loading {
            contentBeforeLoading = state.content
        }
        state.content = .loading

        switch await fetchFirstPage() {
        case .success(let photos)?:
            startList(with: photos)
        case .failure(let error)?:
            state.content = .failed(ErrorMessage(error: error))
        case nil:
            break
        }
    }

    func refresh() async {
        switch await fetchFirstPage() {
        case .success(let photos)?:
            startList(with: photos)
        case .failure(let error)?:
            let message = ErrorMessage(error: error)
            if state.photos.isEmpty {
                state.content = .failed(message)
            } else {
                refreshFailureSubject.send(message)
            }
        case nil:
            break
        }
    }

    /// Fetches the first page. Returns `nil` when the answer is not to be shown:
    /// - another load of the first page started meanwhile. The one started last decides what is shown,
    ///   whichever finishes first;
    /// - the load was cancelled. The screen goes back to what it showed before.
    private func fetchFirstPage() async -> Result<[Photo], any Error>? {
        latestFirstPageLoad += 1
        let thisLoad = latestFirstPageLoad

        let result = await fetch(page: 1)

        guard thisLoad == latestFirstPageLoad else { return nil }
        guard !Task.isCancelled else {
            if state.content == .loading {
                state.content = contentBeforeLoading
            }
            return nil
        }
        return result
    }

    private func fetch(page: Int) async -> Result<[Photo], any Error> {
        do {
            return .success(try await photoService.fetchPhotos(page: page))
        } catch {
            return .failure(error)
        }
    }

    private func startList(with firstPage: [Photo]) {
        listGeneration += 1
        shownIDs = []
        let photos = removingShownPhotos(from: firstPage)
        nextPageNumber = 2
        show(content: photos.isEmpty ? .empty : .photos(photos), nextPage: .idle)
    }

    func loadNextPageIfNeeded(displayedIndex: Int) async {
        let photos = state.photos
        guard
            !photos.isEmpty,
            state.nextPage == .idle,
            displayedIndex >= photos.count - Self.nextPageThreshold
        else { return }

        await loadNextPage()
    }

    func retryNextPage() async {
        guard case .failed = state.nextPage else { return }

        await loadNextPage()
    }

    /// Changes the list and its end in one step, so the screen never draws one without the other.
    private func show(content: GalleryViewState.Content, nextPage: GalleryViewState.NextPage) {
        var newState = state
        newState.content = content
        newState.nextPage = nextPage
        state = newState
    }

    private func loadNextPage() async {
        // Set before the first `await`, so a second call made meanwhile finds a page already loading.
        state.nextPage = .loading
        let requestedGeneration = listGeneration

        // A page of repeats puts no new photo on screen, so nothing would ever ask for the page after it.
        // The loop goes on to that page itself instead of leaving the list stuck.
        for _ in 0..<Self.maxPagesOfRepeats {
            let requestedPage = nextPageNumber
            let result = await fetch(page: requestedPage)

            // The list was replaced while this page was on its way: the page belongs to the old list.
            guard requestedGeneration == listGeneration else { return }
            guard !Task.isCancelled else {
                state.nextPage = .idle
                return
            }

            switch result {
            case .success(let photos) where photos.isEmpty:
                state.nextPage = .finished
                return
            case .success(let photos):
                nextPageNumber = requestedPage + 1
                let newPhotos = removingShownPhotos(from: photos)
                guard newPhotos.isEmpty else {
                    // One assignment, so the screen draws the longer list and the idle footer together.
                    show(content: .photos(state.photos + newPhotos), nextPage: .idle)
                    return
                }
            case .failure(let error):
                state.nextPage = .failed(ErrorMessage(error: error))
                return
            }
        }

        state.nextPage = .finished
    }

    // MARK: - PhotoListSource

    var photos: [Photo] { state.photos }

    var photosPublisher: AnyPublisher<[Photo], Never> {
        $state.map(\.photos).removeDuplicates().eraseToAnyPublisher()
    }

    // MARK: - Repeats

    /// Returns the photos of `page` that are not in the list yet, and remembers them as shown.
    private func removingShownPhotos(from page: [Photo]) -> [Photo] {
        page.filter { shownIDs.insert($0.id).inserted }
    }
}
