/// The photos a person marked as favourites, kept on the device.
protocol FavouritesRepository: Sendable {
    /// Every favourite, the one added last first.
    func allFavourites() async throws -> [Photo]

    /// Keeps `photo` as a favourite. Adding one that is already kept changes nothing.
    func add(_ photo: Photo) async throws

    /// Forgets the favourite with this photo id. Removing one that is not kept changes nothing.
    func remove(id: Photo.ID) async throws
}
