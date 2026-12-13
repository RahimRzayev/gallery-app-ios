import Combine

/// Loads the photo feed page by page and describes what the gallery screen should show.
@MainActor
final class GalleryViewModel {
    @Published private(set) var state = GalleryViewState()

    private let photoService: any PhotoService

    init(photoService: any PhotoService) {
        self.photoService = photoService
    }

    /// Loads the feed from its start. Also the way out of a failed first load.
    func loadFirstPage() async {
        state.content = .loading

        do {
            let photos = try await photoService.fetchPhotos(page: 1)
            state.content = photos.isEmpty ? .empty : .photos(photos)
        } catch {
            state.content = .failed(ErrorMessage(error: error))
        }
    }
}
