import Combine

/// What the pager needs to page through a list of photos.
@MainActor
protocol PhotoPagerViewModeling: AnyObject {
    /// The photo to show: the one tapped at first, then the one last shown. `nil` once it has left the list.
    var currentPhoto: Photo? { get }

    /// Sent when the list changed, so the photos next to the current one may be different now.
    var neighboursChanged: AnyPublisher<Void, Never> { get }

    /// Favourite changes that could not be saved. Each is to be shown once, then forgotten.
    var failures: AnyPublisher<ErrorMessage, Never> { get }

    func photo(before photo: Photo) -> Photo?
    func photo(after photo: Photo) -> Photo?

    /// Call when the page of `photo` has come to rest on screen.
    func didShow(_ photo: Photo)
}

/// Pages through the list the person came from, starting at the photo they tapped.
///
/// Photos are found by id, never by a remembered position: the list can grow while it is paged through.
@MainActor
final class PhotoPagerViewModel: PhotoPagerViewModeling {
    /// Called with the position in the list of each photo that is shown,
    /// so the owner of the list can load more of it before the end is reached.
    var onDisplayPhoto: ((Int) -> Void)?

    var currentPhoto: Photo? { source.photos.first { $0.id == currentID } }

    var neighboursChanged: AnyPublisher<Void, Never> {
        // The first value is the list as it already is, which is no change.
        source.photosPublisher.dropFirst().map { _ in () }.eraseToAnyPublisher()
    }

    var failures: AnyPublisher<ErrorMessage, Never> { favouritesStore.failures }

    private let source: any PhotoListSource
    private let favouritesStore: any FavouritesStoring
    private var currentID: Photo.ID

    init(source: any PhotoListSource, startID: Photo.ID, favouritesStore: any FavouritesStoring) {
        self.source = source
        self.favouritesStore = favouritesStore
        currentID = startID
    }

    func photo(before photo: Photo) -> Photo? {
        neighbour(of: photo, offset: -1)
    }

    func photo(after photo: Photo) -> Photo? {
        neighbour(of: photo, offset: 1)
    }

    func didShow(_ photo: Photo) {
        currentID = photo.id
        if let index = source.photos.firstIndex(where: { $0.id == photo.id }) {
            onDisplayPhoto?(index)
        }
    }

    private func neighbour(of photo: Photo, offset: Int) -> Photo? {
        let photos = source.photos
        guard let index = photos.firstIndex(where: { $0.id == photo.id }) else { return nil }

        let neighbourIndex = index + offset
        return photos.indices.contains(neighbourIndex) ? photos[neighbourIndex] : nil
    }
}
