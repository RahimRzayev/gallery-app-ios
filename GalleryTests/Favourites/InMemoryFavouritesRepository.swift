import Foundation
@testable import Gallery

/// Favourites and their collections kept in memory, for tests of code that uses a repository.
///
/// It records every call, can be told to fail, and can hold calls so a test can act while one is in flight.
/// `FavouriteCollectionsRepositoryTests` holds it to the same rules as the Core Data repository.
actor InMemoryFavouritesRepository: FavouritesRepository, FavouriteCollectionsRepository {
    enum Call: Equatable {
        case allFavourites
        case add(Photo.ID)
        case remove(Photo.ID)
        case allCollections
        case createCollection(String)
        case renameCollection(String)
        case deleteCollection(PhotoCollection.ID)
        case addPhoto(Photo.ID, toCollection: PhotoCollection.ID)
        case removePhoto(Photo.ID, fromCollection: PhotoCollection.ID)
    }

    private(set) var calls: [Call] = []

    /// The calls that change what is stored, in the order they arrived.
    var changes: [Call] {
        calls.filter { $0 != .allFavourites && $0 != .allCollections }
    }

    private var photos: [Photo]
    /// In the order they were created.
    private var collections: [PhotoCollection]
    private var error: (any Error)?
    private var failingCall: Call?
    private var isHolding = false

    /// - Parameters:
    ///   - photos: The favourites to start with, newest first.
    ///   - collections: The collections to start with, oldest first.
    init(photos: [Photo] = [], collections: [PhotoCollection] = []) {
        self.photos = photos
        self.collections = collections
    }

    /// Makes every later call fail with `error`, or succeed again when it is `nil`.
    ///
    /// - Parameter call: When given, only this call fails and every other one succeeds.
    func fail(with error: (any Error)?, onlyOn call: Call? = nil) {
        self.error = error
        failingCall = call
    }

    /// Makes every call wait, from the next one on, until `release()`.
    func hold() {
        isHolding = true
    }

    func release() {
        isHolding = false
    }

    /// Returns once at least `count` calls have arrived.
    func waitForCalls(_ count: Int = 1) async {
        while calls.count < count, !Task.isCancelled {
            await Task.yield()
        }
    }

    /// Returns once at least `count` calls that change what is stored have arrived.
    /// Unlike `waitForCalls`, this does not depend on how often storage was read in between.
    func waitForChanges(_ count: Int = 1) async {
        while changes.count < count, !Task.isCancelled {
            await Task.yield()
        }
    }

    func allFavourites() async throws -> [Photo] {
        try await begin(.allFavourites)
        return photos
    }

    func add(_ photo: Photo) async throws {
        try await begin(.add(photo.id))
        guard !photos.contains(where: { $0.id == photo.id }) else { return }

        photos.insert(photo, at: 0)
    }

    func remove(id: Photo.ID) async throws {
        try await begin(.remove(id))
        photos.removeAll { $0.id == id }
        for index in collections.indices {
            collections[index].photoIDs.remove(id)
        }
    }

    func allCollections() async throws -> [PhotoCollection] {
        try await begin(.allCollections)
        return collections
    }

    func createCollection(id: PhotoCollection.ID, name: String) async throws {
        try await begin(.createCollection(name))
        guard !collections.contains(where: { $0.id == id }) else { return }

        collections.append(PhotoCollection(id: id, name: name))
    }

    func renameCollection(id: PhotoCollection.ID, to name: String) async throws {
        try await begin(.renameCollection(name))
        guard let index = collections.firstIndex(where: { $0.id == id }) else { return }

        collections[index].name = name
    }

    func deleteCollection(id: PhotoCollection.ID) async throws {
        try await begin(.deleteCollection(id))
        collections.removeAll { $0.id == id }
    }

    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async throws {
        try await begin(.addPhoto(id, toCollection: collectionID))
        guard
            photos.contains(where: { $0.id == id }),
            let index = collections.firstIndex(where: { $0.id == collectionID })
        else { return }

        collections[index].photoIDs.insert(id)
    }

    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async throws {
        try await begin(.removePhoto(id, fromCollection: collectionID))
        guard let index = collections.firstIndex(where: { $0.id == collectionID }) else { return }

        collections[index].photoIDs.remove(id)
    }

    private func begin(_ call: Call) async throws {
        calls.append(call)
        while isHolding, !Task.isCancelled {
            await Task.yield()
        }
        if let error, failingCall == nil || failingCall == call {
            throw error
        }
    }
}

extension FavouritesStore {
    /// A store over empty storage, for tests in which favourites play no part.
    static func withoutFavourites() -> FavouritesStore {
        FavouritesStore(repository: InMemoryFavouritesRepository())
    }
}
