import Combine

/// What the favourites screen needs from its view model: a stream of states to draw and the things
/// a person can do to a favourite and to a collection there.
@MainActor
protocol FavouritesViewModeling: AnyObject {
    /// What the screen should show: the current state at once, then every change.
    var statePublisher: AnyPublisher<FavouritesViewState, Never> { get }

    /// Stops the photo with this id being a favourite.
    func remove(id: Photo.ID) async

    /// Shows the photos of one collection only, or all favourites when `id` is `nil`.
    func selectCollection(id: PhotoCollection.ID?)

    /// Makes a collection and, when `photoID` is given, puts that favourite into it.
    func createCollection(named name: String, holding photoID: Photo.ID?) async

    func renameCollection(id: PhotoCollection.ID, to name: String) async

    /// The photos of the collection stay favourites.
    func deleteCollection(id: PhotoCollection.ID) async

    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async

    /// The photo stays a favourite.
    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async
}
