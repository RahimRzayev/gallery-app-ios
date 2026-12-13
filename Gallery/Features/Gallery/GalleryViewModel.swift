import Combine

/// Loads the photo feed page by page and describes what the gallery screen should show.
@MainActor
final class GalleryViewModel {
    /// The next page is asked for once a photo this close to the end of the list is shown.
    static let nextPageThreshold = 10

    @Published private(set) var state = GalleryViewState()

    private let photoService: any PhotoService
    private var nextPageNumber = 1
    /// Ids already in the list. The feed shifts while it is being read, so a later page can repeat a photo.
    private var shownIDs: Set<Photo.ID> = []

    init(photoService: any PhotoService) {
        self.photoService = photoService
    }

    /// Loads the feed from its start. Also the way out of a failed first load.
    func loadFirstPage() async {
        state.content = .loading

        do {
            let photos = try await photoService.fetchPhotos(page: 1)
            shownIDs = []
            let newPhotos = removingShownPhotos(from: photos)
            state.content = newPhotos.isEmpty ? .empty : .photos(newPhotos)
            nextPageNumber = 2
        } catch {
            state.content = .failed(ErrorMessage(error: error))
        }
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

        do {
            let photos = try await photoService.fetchPhotos(page: nextPageNumber)
            guard !photos.isEmpty else {
                state.nextPage = .finished
                return
            }

            state.content = .photos(state.photos + removingShownPhotos(from: photos))
            nextPageNumber += 1
            state.nextPage = .idle
        } catch {
            state.nextPage = .failed(ErrorMessage(error: error))
        }
    }

    /// Returns the photos of `page` that are not in the list yet, and remembers them as shown.
    private func removingShownPhotos(from page: [Photo]) -> [Photo] {
        page.filter { shownIDs.insert($0.id).inserted }
    }
}
