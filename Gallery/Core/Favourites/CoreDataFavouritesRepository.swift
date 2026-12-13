import CoreData

/// Favourites kept in a Core Data database.
///
/// The database opens in the background as soon as the repository is created, so creating one never
/// delays the first screen. Every call waits for it; if it could not be opened, every call throws.
/// All work runs on one background context, which does one thing at a time: two calls cannot interleave.
final class CoreDataFavouritesRepository: FavouritesRepository {
    private let context: Task<NSManagedObjectContext, any Error>
    private let now: @Sendable () -> Date

    /// - Parameters:
    ///   - storeURL: The database file. Created when it does not exist yet.
    ///   - now: The current time, used to remember when a photo became a favourite.
    init(storeURL: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
        context = Task {
            try await PersistentStore.open(at: storeURL).newBackgroundContext()
        }
    }

    func allFavourites() async throws -> [Photo] {
        let context = try await context.value
        return try await context.perform {
            let request = FavouritePhotoEntity.request()
            request.sortDescriptors = [NSSortDescriptor(key: "addedAt", ascending: false)]
            // Managed objects stay inside this block; only `Photo` values leave it.
            return try context.fetch(request).map(\.photo)
        }
    }

    func add(_ photo: Photo) async throws {
        let context = try await context.value
        let addedAt = now()
        try await context.perform {
            guard try context.count(for: FavouritePhotoEntity.request(id: photo.id)) == 0 else { return }

            FavouritePhotoEntity(context: context).fill(from: photo, addedAt: addedAt)
            try context.save()
        }
    }
}
