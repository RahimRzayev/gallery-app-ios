import Combine

/// Loads the photo feed page by page and describes what the gallery screen should show.
///
/// A cancelled load is never shown as a failure: whoever cancelled it stopped waiting for the answer,
/// and the feed itself did nothing wrong. The screen goes back to what it showed before the load.
@MainActor
final class GalleryViewModel {
    /// The next page is asked for once a photo this close to the end of the list is shown.
    static let nextPageThreshold = 10

    @Published private(set) var state = GalleryViewState()

    /// Reasons a refresh failed while photos stayed on screen. Each is to be shown once, then forgotten.
    var refreshFailures: AnyPublisher<ErrorMessage, Never> { refreshFailureSubject.eraseToAnyPublisher() }

    private let refreshFailureSubject = PassthroughSubject<ErrorMessage, Never>()
    private let photoService: any PhotoService
    private var nextPageNumber = 1
    /// Goes up each time a load of the first page starts, so a load overtaken by a later one can be recognised.
    private var firstPageLoadCount = 0
    /// Goes up each time the list is replaced, so a page requested for an earlier list can be recognised.
    private var listGeneration = 0
    /// Ids already in the list. The feed shifts while it is being read, so a later page can repeat a photo.
    private var shownIDs: Set<Photo.ID> = []

    init(photoService: any PhotoService) {
        self.photoService = photoService
    }

    /// Loads the feed from its start. Also the way out of a failed first load.
    func loadFirstPage() async {
        let shownBefore = state.content
        state.content = .loading

        switch await fetchFirstPage() {
        case .success(let photos)?:
            startList(with: photos)
        case .failure(is CancellationError)?:
            state.content = shownBefore
        case .failure(let error)?:
            state.content = .failed(ErrorMessage(error: error))
        case nil:
            break
        }
    }

    /// Replaces the list with the current first page. The photos on screen stay until it arrives,
    /// and stay for good if it does not.
    func refresh() async {
        switch await fetchFirstPage() {
        case .success(let photos)?:
            startList(with: photos)
        case .failure(is CancellationError)?, nil:
            break
        case .failure(let error)?:
            let message = ErrorMessage(error: error)
            if state.photos.isEmpty {
                state.content = .failed(message)
            } else {
                refreshFailureSubject.send(message)
            }
        }
    }

    /// Fetches the first page. Returns `nil` when another load of the first page started meanwhile:
    /// the one started last decides what is shown, whichever finishes first.
    private func fetchFirstPage() async -> Result<[Photo], any Error>? {
        firstPageLoadCount += 1
        let load = firstPageLoadCount

        let result: Result<[Photo], any Error>
        do {
            result = .success(try await photoService.fetchPhotos(page: 1))
        } catch {
            result = .failure(error)
        }
        return load == firstPageLoadCount ? result : nil
    }

    private func startList(with firstPage: [Photo]) {
        listGeneration += 1
        shownIDs = []
        let photos = removingShownPhotos(from: firstPage)
        nextPageNumber = 2
        state = GalleryViewState(content: photos.isEmpty ? .empty : .photos(photos), nextPage: .idle)
    }

    /// Call when the photo at `displayedIndex` comes on screen.
    func loadNextPageIfNeeded(displayedIndex: Int) async {
        let photos = state.photos
        guard
            !photos.isEmpty,
            state.nextPage == .idle,
            displayedIndex >= photos.count - Self.nextPageThreshold
        else { return }

        await loadNextPage()
    }

    /// Asks again for a next page that failed. Scrolling alone never does, so a failing feed is not hammered.
    func retryNextPage() async {
        guard case .failed = state.nextPage else { return }

        await loadNextPage()
    }

    private func loadNextPage() async {
        // Set before the first `await`, so a second call made meanwhile finds a page already loading.
        state.nextPage = .loading
        let requestedGeneration = listGeneration

        while true {
            let requestedPage = nextPageNumber

            let result: Result<[Photo], any Error>
            do {
                result = .success(try await photoService.fetchPhotos(page: requestedPage))
            } catch {
                result = .failure(error)
            }

            // The list was replaced while this page was on its way: the page belongs to the old list.
            guard requestedGeneration == listGeneration else { return }

            switch result {
            case .success(let photos) where photos.isEmpty:
                state.nextPage = .finished
                return
            case .success(let photos):
                nextPageNumber = requestedPage + 1
                let newPhotos = removingShownPhotos(from: photos)
                // A page of repeats puts no new photo on screen, so nothing would ever ask for the page
                // after it. Go on to that page now instead of leaving the list stuck.
                guard !newPhotos.isEmpty else { continue }

                // One assignment, so the screen draws the longer list and the idle footer together.
                state = GalleryViewState(content: .photos(state.photos + newPhotos), nextPage: .idle)
                return
            case .failure(is CancellationError):
                state.nextPage = .idle
                return
            case .failure(let error):
                state.nextPage = .failed(ErrorMessage(error: error))
                return
            }
        }
    }

    /// Returns the photos of `page` that are not in the list yet, and remembers them as shown.
    private func removingShownPhotos(from page: [Photo]) -> [Photo] {
        page.filter { shownIDs.insert($0.id).inserted }
    }
}
