@testable import Gallery

/// Favourites kept in memory, for tests of code that only needs some repository.
actor InMemoryFavouritesRepository: FavouritesRepository {
    private var photos: [Photo] = []

    func allFavourites() -> [Photo] {
        photos
    }

    func favouriteIDs() -> Set<Photo.ID> {
        Set(photos.map(\.id))
    }

    func add(_ photo: Photo) {
        guard !photos.contains(where: { $0.id == photo.id }) else { return }

        photos.insert(photo, at: 0)
    }

    func remove(id: Photo.ID) {
        photos.removeAll { $0.id == id }
    }
}
