/// Everything the gallery screen shows, as one value.
struct GalleryViewState: Equatable {
    var content: Content = .loading
    var nextPage: NextPage = .idle
    /// The photos that carry a heart. May name photos that are not in the list.
    var favouriteIDs: Set<Photo.ID> = []

    /// What fills the screen.
    enum Content: Equatable {
        case loading
        case empty
        case failed(ErrorMessage)
        case photos([Photo])
    }

    /// What the end of the list shows.
    enum NextPage: Equatable {
        case idle
        case loading
        case failed(ErrorMessage)
        /// The feed has no more photos.
        case finished
    }

    var photos: [Photo] {
        if case .photos(let photos) = content {
            return photos
        }
        return []
    }
}
