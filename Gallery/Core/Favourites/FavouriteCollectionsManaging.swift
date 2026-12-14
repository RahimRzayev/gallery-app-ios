import Combine

/// The collections of favourites, for the screen that shows and changes them.
///
/// Every change shows at once and returns when saving it has succeeded or failed. One that failed is
/// reported through the store's `failures` and undone as soon as no other change is still being saved.
@MainActor
protocol FavouriteCollectionsManaging: AnyObject {
    /// The collections, the one created first first: the current list at once, then every change.
    var collectionsPublisher: AnyPublisher<[PhotoCollection], Never> { get }

    /// Makes a new, empty collection. Space around the name is cut off.
    /// - Returns: The id of the new collection, or `nil` when the name was empty and nothing was made.
    @discardableResult
    func createCollection(named name: String) async -> PhotoCollection.ID?

    /// Does nothing when the new name is empty.
    func renameCollection(id: PhotoCollection.ID, to name: String) async

    /// The photos in the collection stay favourites.
    func deleteCollection(id: PhotoCollection.ID) async

    /// Does nothing when the photo is not a favourite.
    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async

    /// The photo stays a favourite.
    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async
}
