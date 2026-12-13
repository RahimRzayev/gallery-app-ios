import CoreData

/// Opens the app's Core Data database.
///
/// A change to the schema needs a new version of the model inside `Gallery.xcdatamodeld`. Core Data then
/// migrates existing databases when it opens them. Editing the current version in place would make
/// every database written so far unreadable.
enum PersistentStore {
    enum OpeningError: Error {
        /// The compiled data model is not in the app bundle.
        case modelNotFound
    }

    /// The data model, loaded once. A second copy in the same process would make Core Data
    /// unable to tell which copy an entity belongs to.
    ///
    /// `nonisolated(unsafe)` because Core Data does not mark the type `Sendable`. Sharing it is safe:
    /// nothing here changes the model after loading it, and Core Data itself forbids changes once
    /// a store uses it. To be removed when the SDK marks `NSManagedObjectModel` as `Sendable`.
    nonisolated(unsafe) private static let model: NSManagedObjectModel? = Bundle(for: FavouritePhotoEntity.self)
        .url(forResource: "Gallery", withExtension: "momd")
        .flatMap(NSManagedObjectModel.init(contentsOf:))

    /// Opens the database file at `url`, creating it and its folder when they do not exist yet.
    static func open(at url: URL) async throws -> NSPersistentContainer {
        guard let model else { throw OpeningError.modelNotFound }

        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)

        let container = NSPersistentContainer(name: "Gallery", managedObjectModel: model)
        let description = NSPersistentStoreDescription(url: url)
        // Opening, and migrating after a schema change, then happens on Core Data's own queue
        // instead of holding up the thread that asked.
        description.shouldAddStoreAsynchronously = true
        container.persistentStoreDescriptions = [description]
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            container.loadPersistentStores { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
        return container
    }
}
