import CoreData
import Foundation
@testable import Gallery
import Testing

/// Checks that a database written by the first version of the app still opens, with its favourites,
/// under the current data model.
@Suite("PersistentStore migration")
final class PersistentStoreMigrationTests {
    private let folder = URL.temporaryDirectory.appending(path: "migration-tests-\(UUID().uuidString)")
    private var storeURL: URL { folder.appending(path: "Gallery.sqlite") }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The first version of the data model, as compiled into the app.
    private func firstModel() throws -> NSManagedObjectModel {
        let bundle = Bundle(for: FavouritePhotoEntity.self)
        let versions = try #require(bundle.url(forResource: "Gallery", withExtension: "momd"))
        return try #require(NSManagedObjectModel(contentsOf: versions.appending(path: "Gallery.mom")))
    }

    /// Writes a database the way the first version of the app did: with its model, holding `photos`.
    private func writeFirstVersionDatabase(holding photos: [Photo]) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: try firstModel())
        let store = try coordinator.addPersistentStore(type: .sqlite, at: storeURL)
        let context = NSManagedObjectContext(.privateQueue)
        context.persistentStoreCoordinator = coordinator
        try context.performAndWait {
            for (offset, photo) in photos.enumerated() {
                let row = NSEntityDescription.insertNewObject(forEntityName: "FavouritePhoto", into: context)
                let favourite = try #require(row as? FavouritePhotoEntity)
                // Later photos were added later, so the list comes back newest first.
                favourite.fill(from: photo, addedAt: Date(timeIntervalSinceReferenceDate: Double(offset)))
            }
            try context.save()
        }
        try coordinator.remove(store)
    }

    @Test("the first version of the data model is the one that shipped: it must never be edited")
    func firstModelIsUntouched() throws {
        let hash = try #require(firstModel().entityVersionHashesByName["FavouritePhoto"])

        // Core Data tells databases apart by this number. A change to the first version would make
        // every database written by the released app unreadable.
        #expect(
            hash.map { String(format: "%02x", $0) }.joined()
                == "77d54a75f0bfb3f58b7cfe3240ac0ea7616e1e54879e7cf2dfc313dc6023c343"
        )
    }

    @Test("a database from the first version opens with its favourites and takes new ones")
    func firstVersionDatabaseOpens() async throws {
        try writeFirstVersionDatabase(holding: [Photo.sample(id: "old-1"), Photo.sample(id: "old-2")])

        let sut = CoreDataFavouritesRepository(storeURL: storeURL) { Date(timeIntervalSinceReferenceDate: 100) }
        #expect(try await sut.allFavourites() == [Photo.sample(id: "old-2"), Photo.sample(id: "old-1")])
        #expect(try await sut.allCollections().isEmpty)

        try await sut.add(Photo.sample(id: "new"))
        let nature = UUID()
        try await sut.createCollection(id: nature, name: "Nature")
        try await sut.addPhoto(id: "old-1", toCollection: nature)
        try await sut.addPhoto(id: "new", toCollection: nature)

        // A second look through a fresh repository: everything above reached the file.
        let reopened = CoreDataFavouritesRepository(storeURL: storeURL)
        #expect(
            try await reopened.allFavourites()
                == [Photo.sample(id: "new"), Photo.sample(id: "old-2"), Photo.sample(id: "old-1")]
        )
        #expect(
            try await reopened.allCollections()
                == [PhotoCollection(id: nature, name: "Nature", photoIDs: ["old-1", "new"])]
        )
    }
}
