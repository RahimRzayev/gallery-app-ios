import Combine

/// Whether the favourites kept on the device can be shown.
enum FavouritesAvailability: Equatable, Sendable {
    /// Storage has not answered yet.
    case loading
    case available
    /// Storage could not be read. An empty list would be a lie: the favourites may be there.
    case unavailable
}

/// The favourites as a list, for the screen that shows all of them.
///
/// Kept apart from `FavouritesStoring`: a screen with one heart needs to know which photos are
/// favourites, not what the others look like.
@MainActor
protocol FavouritesListing: AnyObject {
    /// The favourites, the one added last first: the current list at once, then every change.
    var favouritesPublisher: AnyPublisher<[Photo], Never> { get }

    /// Whether the list can be trusted: the current answer at once, then every change.
    var availabilityPublisher: AnyPublisher<FavouritesAvailability, Never> { get }

    /// Stops the photo with this id being a favourite. Does nothing when it is not one,
    /// so asking twice cannot bring it back.
    func remove(id: Photo.ID) async
}
