/// The photos a person marked as favourites, kept on the device.
protocol FavouritesRepository: Sendable {
    /// Every favourite.
    func allFavourites() async throws -> [Photo]

    /// Keeps `photo` as a favourite.
    func add(_ photo: Photo) async throws
}
