import Foundation

/// The collections a person sorted their favourites into, kept on the device.
///
/// Every change that names a collection or a favourite that is not kept changes nothing,
/// so a change asked for twice, or after the thing was deleted, is harmless.
protocol FavouriteCollectionsRepository: Sendable {
    /// Every collection, the one created first first.
    func allCollections() async throws -> [PhotoCollection]

    /// Keeps a new, empty collection. The caller chooses the id, so it can show the collection
    /// before storage has answered.
    func createCollection(id: PhotoCollection.ID, name: String) async throws

    func renameCollection(id: PhotoCollection.ID, to name: String) async throws

    /// Forgets the collection. The photos in it stay favourites.
    func deleteCollection(id: PhotoCollection.ID) async throws

    /// Puts a favourite into a collection.
    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async throws

    /// Takes a favourite out of a collection. It stays a favourite.
    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async throws
}
