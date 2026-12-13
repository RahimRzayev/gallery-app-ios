import CoreData

/// Favourites kept in a Core Data database.
///
/// The database opens in the background as soon as the repository is created, so creating one never
/// delays the first screen. Every call waits for it; if it could not be opened, every call throws.
/// All work runs on one background context, which does one thing at a time: two calls cannot interleave.
final class CoreDataFavouritesRepository: FavouritesRepository {
    private let context: Task<NSManagedObjectContext, any Error>

    /// - Parameter storeURL: The database file. Created when it does not exist yet.
    init(storeURL: URL) {
        context = Task {
            try await PersistentStore.open(at: storeURL).newBackgroundContext()
        }
    }

    func allFavourites() async throws -> [Photo] {
        let context = try await context.value
        return try await context.perform {
            // Managed objects stay inside this block; only `Photo` values leave it.
            try context.fetch(FavouritePhotoEntity.request()).map(\.photo)
        }
    }

    func add(_ photo: Photo) async throws {
        let context = try await context.value
        try await context.perform {
            guard try context.count(for: FavouritePhotoEntity.request(id: photo.id)) == 0 else { return }

            FavouritePhotoEntity(context: context).fill(from: photo, addedAt: Date())
            try context.save()
        }
    }
}
