import CoreData

/// Favourites kept in a Core Data database.
///
/// The database opens in the background as soon as the repository is created, so creating one never
/// delays the first screen. Every call waits for it; if it could not be opened, every call throws.
/// All work runs on one background context, which does one thing at a time: two calls cannot interleave.
/// Uniqueness is the database's job, not this context's, so a second repository on the same file is safe.
final class CoreDataFavouritesRepository: FavouritesRepository {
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

    func favouriteIDs() async throws -> Set<Photo.ID> {
        let context = try await context.value
        return try await context.perform {
            let rows = try context.fetch(FavouritePhotoEntity.idsRequest())
            return Set(rows.compactMap { $0[FavouritePhotoEntity.idKey] as? String })
        }
    }

    func add(_ photo: Photo) async throws {
        let context = try await context.value
        let addedAt = now()
        try await context.perform {
            FavouritePhotoEntity(context: context).fill(from: photo, addedAt: addedAt)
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
