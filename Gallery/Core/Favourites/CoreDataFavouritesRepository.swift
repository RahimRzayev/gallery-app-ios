import CoreData

/// Favourites, and the collections they are sorted into, kept in a Core Data database.
///
/// The database opens in the background as soon as the repository is created, so creating one never
/// delays the first screen. Every call waits for it; if it could not be opened, every call throws.
/// All work runs on one background context, which does one thing at a time: two calls cannot interleave.
/// Uniqueness is the database's job, not this context's, so a second repository on the same file is safe.
final class CoreDataFavouritesRepository: FavouritesRepository, FavouriteCollectionsRepository {
    private let context: Task<NSManagedObjectContext, any Error>
    private let now: @Sendable () -> Date

    /// - Parameters:
    ///   - storeURL: The database file. Created when it does not exist yet.
    ///   - now: The current time, used to remember when a photo became a favourite.
    init(storeURL: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
        context = Task {
            let context = try await PersistentStore.open(at: storeURL).newBackgroundContext()
            // The model declares a photo's id unique. When a photo that is already stored is added again,
            // from this context or from another one on the same file, the stored row wins and the new
            // one is dropped: adding twice keeps one, with the date it was first added.
            context.mergePolicy = NSMergePolicy(merge: .mergeByPropertyStoreTrumpMergePolicyType)
            return context
        }
    }

    func allFavourites() async throws -> [Photo] {
        let context = try await context.value
        return try await context.perform {
            let request = FavouritePhotoEntity.request()
            // The id settles the order of photos added at the same moment, so the list never reshuffles.
            request.sortDescriptors = [
                NSSortDescriptor(keyPath: \FavouritePhotoEntity.addedAt, ascending: false),
                NSSortDescriptor(keyPath: \FavouritePhotoEntity.id, ascending: true)
            ]
            // Managed objects stay inside this block; only `Photo` values leave it.
            return try context.fetch(request).map(\.photo)
        }
    }

    func add(_ photo: Photo) async throws {
        let context = try await context.value
        let addedAt = now()
        try await context.perform {
            try FavouritePhotoEntity.insert(into: context).fill(from: photo, addedAt: addedAt)
            try Self.save(context)
        }
    }

    func remove(id: Photo.ID) async throws {
        let context = try await context.value
        try await context.perform {
            let matches = try context.fetch(FavouritePhotoEntity.request(id: id))
            guard !matches.isEmpty else { return }

            matches.forEach(context.delete)
            try Self.save(context)
        }
    }

    // MARK: - Collections

    func allCollections() async throws -> [PhotoCollection] {
        let context = try await context.value
        return try await context.perform {
            let request = PhotoCollectionEntity.request()
            // The id settles the order of collections created at the same moment.
            request.sortDescriptors = [
                NSSortDescriptor(keyPath: \PhotoCollectionEntity.createdAt, ascending: true),
                NSSortDescriptor(keyPath: \PhotoCollectionEntity.id, ascending: true)
            ]
            return try context.fetch(request).map(\.collection)
        }
    }

    func createCollection(id: PhotoCollection.ID, name: String) async throws {
        let context = try await context.value
        let createdAt = now()
        try await context.perform {
            guard try context.fetch(PhotoCollectionEntity.request(id: id)).isEmpty else { return }

            let collection = try PhotoCollectionEntity.insert(into: context)
            collection.id = id
            collection.name = name
            collection.createdAt = createdAt
            try Self.save(context)
        }
    }

    func renameCollection(id: PhotoCollection.ID, to name: String) async throws {
        try await change(collectionWithID: id) { collection, _ in
            collection.name = name
        }
    }

    func deleteCollection(id: PhotoCollection.ID) async throws {
        try await change(collectionWithID: id) { collection, context in
            // The model takes the collection out of its photos; the photos themselves stay.
            context.delete(collection)
        }
    }

    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async throws {
        try await change(collectionWithID: collectionID) { collection, context in
            guard let photo = try context.fetch(FavouritePhotoEntity.request(id: id)).first else { return }

            collection.photos.insert(photo)
        }
    }

    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async throws {
        try await change(collectionWithID: collectionID) { collection, _ in
            collection.photos = collection.photos.filter { $0.id != id }
        }
    }

    /// Finds the collection, lets `change` alter it and saves. Does nothing when there is no such collection.
    private func change(
        collectionWithID id: PhotoCollection.ID,
        _ change: @escaping @Sendable (PhotoCollectionEntity, NSManagedObjectContext) throws -> Void
    ) async throws {
        let context = try await context.value
        try await context.perform {
            guard let collection = try context.fetch(PhotoCollectionEntity.request(id: id)).first else { return }

            try change(collection, context)
            try Self.save(context)
        }
    }

    /// Saves, and drops the unsaved changes when saving fails. The context lives as long as the app:
    /// changes left in it would be written by the next save, after the caller was told they had failed.
    private static func save(_ context: NSManagedObjectContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}
