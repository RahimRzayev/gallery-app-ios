/// Everything the favourites screen shows, as one value.
enum FavouritesViewState: Equatable {
    /// Storage has not answered yet.
    case loading
    /// The favourites cannot be read. Not the same as having none.
    case unavailable(ErrorMessage)
    case empty
    /// The favourites, the one added last first.
    case photos([Photo])

    var photos: [Photo] {
        if case .photos(let photos) = self {
            return photos
        }
        return []
    }
}
