import Combine

/// What the favourites screen needs from its view model: a stream of states to draw and the one thing
/// a person can do to a favourite there.
@MainActor
protocol FavouritesViewModeling: AnyObject {
    /// What the screen should show: the current state at once, then every change.
    var statePublisher: AnyPublisher<FavouritesViewState, Never> { get }

    /// Stops the photo with this id being a favourite.
    func remove(id: Photo.ID) async
}
