import Combine

/// What the pager needs to page through a list of photos.
@MainActor
protocol PhotoPagerViewModeling: AnyObject {
    /// The photo to show: the one tapped at first, then the one last shown. `nil` once it has left the list.
    var currentPhoto: Photo? { get }

    /// Sent when the list changed, so the photos next to the current one may be different now.
    var neighboursChanged: AnyPublisher<Void, Never> { get }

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

    var currentPhoto: Photo? { photos.first { $0.id == currentID } }

    var neighboursChanged: AnyPublisher<Void, Never> { neighboursSubject.eraseToAnyPublisher() }

    private let neighboursSubject = PassthroughSubject<Void, Never>()
    /// The list as this view model last heard of it.
    ///
    /// Kept here and not read from the source each time: a publisher announces a new list just
    /// before the source itself holds it, and the screen asks for the neighbours the moment it is told.
    private var photos: [Photo]
    private var currentID: Photo.ID
    private var subscription: AnyCancellable?

    init(source: any PhotoListSource, startID: Photo.ID) {
        photos = source.photos
        currentID = startID
        subscription = source.photosPublisher.sink { [weak self] photos in
            self?.listChanged(to: photos)
        }
    }

    func photo(before photo: Photo) -> Photo? {
        neighbour(of: photo, offset: -1)
    }

    func photo(after photo: Photo) -> Photo? {
        neighbour(of: photo, offset: 1)
    }

    func didShow(_ photo: Photo) {
        currentID = photo.id
        if let index = photos.firstIndex(where: { $0.id == photo.id }) {
            onDisplayPhoto?(index)
        }
    }

    private func listChanged(to newPhotos: [Photo]) {
        // The publisher starts with the list as it already is, which is no change.
        guard newPhotos != photos else { return }

        photos = newPhotos
        neighboursSubject.send()
    }

    private func neighbour(of photo: Photo, offset: Int) -> Photo? {
        guard let index = photos.firstIndex(where: { $0.id == photo.id }) else { return nil }

        let neighbourIndex = index + offset
        return photos.indices.contains(neighbourIndex) ? photos[neighbourIndex] : nil
    }
}
