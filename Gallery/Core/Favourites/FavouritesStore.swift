import Combine
import Foundation

/// Keeps the favourites, and the collections they are sorted into, in memory and in step with storage.
///
/// A change shows at once and is saved afterwards. The store runs its own saves, one after the other
/// in the order they were asked for: a save goes on when the screen that asked for it has gone, and two
/// quick taps on a heart cannot reach storage in the wrong order.
@MainActor
final class FavouritesStore: FavouritesStoring, FavouritesListing, FavouriteCollectionsManaging {
    /// What the screens show: storage as last known, plus the changes still being saved. Newest first.
    @Published private(set) var favourites: [Photo] = []
    /// The collections as the screens show them, oldest first. Kept in step with
    /// storage the same way as `favourites`.
    @Published private(set) var collections: [PhotoCollection] = []
    /// Follows `storageState`, but only once nothing is being saved and the list is in step with storage.
    /// No screen then hears "read" a moment before the photos that were read arrive.
    @Published private(set) var availability = FavouritesAvailability.loading

    var favouriteIDs: Set<Photo.ID> { Set(favourites.map(\.id)) }

    var favouritesPublisher: AnyPublisher<[Photo], Never> { $favourites.eraseToAnyPublisher() }
    var availabilityPublisher: AnyPublisher<FavouritesAvailability, Never> {
        $availability.removeDuplicates().eraseToAnyPublisher()
    }
    var favouriteIDsPublisher: AnyPublisher<Set<Photo.ID>, Never> {
        $favourites.map { Set($0.map(\.id)) }.removeDuplicates().eraseToAnyPublisher()
    }
    var collectionsPublisher: AnyPublisher<[PhotoCollection], Never> {
        $collections.removeDuplicates().eraseToAnyPublisher()
    }
    var failures: AnyPublisher<ErrorMessage, Never> { failureSubject.eraseToAnyPublisher() }

    private let failureSubject = PassthroughSubject<ErrorMessage, Never>()
    private let repository: any FavouritesRepository & FavouriteCollectionsRepository
    private let imageKeeper: (any ImageKeeping)?
    /// The newest list of pictures to keep that the image keeper has not been given yet.
    private var picturesToKeep: [URL]?
    private var isTellingImageKeeper = false
    /// What storage is known to hold, in its order.
    private var storedFavourites: [Photo] = []
    private var storedCollections: [PhotoCollection] = []
    /// What the last attempt to read storage ended in.
    private var storageState = FavouritesAvailability.loading
    private var lastOperation: Task<Void, Never>?
    private var unfinishedOperations = 0

    /// - Parameter imageKeeper: Keeps the pictures of the favourites on the device, so they can be
    ///   looked at offline. Without one, the pictures are only as lasting as the image cache.
    init(
        repository: any FavouritesRepository & FavouriteCollectionsRepository,
        imageKeeper: (any ImageKeeping)? = nil
    ) {
        self.repository = repository
        self.imageKeeper = imageKeeper
    }

    func load() async {
        await run { [self] in
            await readStorage()
        }
    }

    func toggle(_ photo: Photo) async {
        if favouriteIDs.contains(photo.id) {
            await remove(id: photo.id)
        } else {
            await add(photo)
        }
    }

    func remove(id: Photo.ID) async {
        guard favouriteIDs.contains(id) else { return }

        favourites.removeAll { $0.id == id }
        // A collection holds favourites only. Storage takes the photo out of each on its own.
        collections = collections.without(photoWithID: id)
        await save { [self] in
            try await repository.remove(id: id)
            storedFavourites.removeAll { $0.id == id }
            storedCollections = storedCollections.without(photoWithID: id)
        }
    }

    // MARK: - Collections

    @discardableResult
    func createCollection(named name: String) async -> PhotoCollection.ID? {
        guard let name = Self.usableName(from: name) else { return nil }

        let collection = PhotoCollection(id: UUID(), name: name)
        collections.append(collection)
        await save(orReport: .collectionNotSaved) { [self] in
            try await repository.createCollection(id: collection.id, name: name)
            storedCollections.append(collection)
        }
        return collection.id
    }

    func renameCollection(id: PhotoCollection.ID, to name: String) async {
        guard let name = Self.usableName(from: name) else { return }

        await change(collectionWithID: id) { $0.name = name } inStorage: { [repository] in
            try await repository.renameCollection(id: id, to: name)
        }
    }

    func deleteCollection(id: PhotoCollection.ID) async {
        guard collections.contains(where: { $0.id == id }) else { return }

        collections.removeAll { $0.id == id }
        await save(orReport: .collectionNotSaved) { [self] in
            try await repository.deleteCollection(id: id)
            storedCollections.removeAll { $0.id == id }
        }
    }

    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async {
        guard
            favouriteIDs.contains(id),
            let index = collections.firstIndex(where: { $0.id == collectionID })
        else { return }

        collections[index].photoIDs.insert(id)
        await save(orReport: .collectionNotSaved) { [self] in
            try await repository.addPhoto(id: id, toCollection: collectionID)
            // Storage takes a photo only while it is a favourite there. Its heart may have been tapped
            // a moment ago and failed to save: then storage did nothing, and neither does this.
            guard
                storedFavourites.contains(where: { $0.id == id }),
                let index = storedCollections.firstIndex(where: { $0.id == collectionID })
            else { return }

            storedCollections[index].photoIDs.insert(id)
        }
    }

    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async {
        await change(collectionWithID: collectionID) { $0.photoIDs.remove(id) } inStorage: { [repository] in
            try await repository.removePhoto(id: id, fromCollection: collectionID)
        }
    }

    /// A name with the space around it cut off, or `nil` when nothing is left to call a collection by.
    private static func usableName(from name: String) -> String? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    /// Shows one collection changed at once, then saves the change. Does nothing when there is no such collection.
    private func change(
        collectionWithID id: PhotoCollection.ID,
        _ change: @escaping @MainActor (inout PhotoCollection) -> Void,
        inStorage persist: @escaping @Sendable () async throws -> Void
    ) async {
        guard let index = collections.firstIndex(where: { $0.id == id }) else { return }

        change(&collections[index])
        await save(orReport: .collectionNotSaved) { [self] in
            try await persist()
            // Looked up again: the list may have changed while storage was busy.
            if let index = storedCollections.firstIndex(where: { $0.id == id }) {
                change(&storedCollections[index])
            }
        }
    }

    private func add(_ photo: Photo) async {
        favourites.insert(photo, at: 0)
        await save { [self] in
            try await repository.add(photo)
            // Storage keeps a photo once. It may already be there when the list was read just now.
            if !storedFavourites.contains(where: { $0.id == photo.id }) {
                storedFavourites.insert(photo, at: 0)
            }
        }
    }

    /// Runs one change of storage in its turn and reports it when it fails.
    private func save(
        orReport failure: ErrorMessage = .favouriteNotSaved,
        _ change: @escaping @MainActor () async throws -> Void
    ) async {
        await run { [self] in
            // A read that failed at launch is tried again before the change is saved. Otherwise the
            // favourites from earlier would show as empty hearts until the next launch.
            if storageState != .available {
                await readStorage()
            }

            do {
                try await change()
            } catch {
                failureSubject.send(failure)
            }
        }
    }

    /// A database that cannot be read leaves the list as it is. The next change tries again.
    private func readStorage() async {
        guard
            let favourites = try? await repository.allFavourites(),
            let collections = try? await repository.allCollections()
        else {
            storageState = .unavailable
            return
        }

        storedFavourites = favourites
        storedCollections = collections
        storageState = .available
    }

    /// Tells the image keeper which pictures belong to favourites now: the grid's and the detail screen's.
    ///
    /// Follows what storage holds, not what is shown: a change that failed to save must not cost a
    /// kept picture. And never on a guess: while storage cannot be read, nothing is given up.
    private func keepPicturesOfStoredFavourites() {
        guard let imageKeeper, storageState == .available else { return }

        // The whole list every time, also when it is the same as before: a picture that could not
        // be downloaded last time gets another try.
        picturesToKeep = storedFavourites.flatMap(\.imageURLs.shownOnScreens)
        guard !isTellingImageKeeper else { return }

        isTellingImageKeeper = true
        // Downloading can take long and nobody waits for it.
        Task(priority: .utility) {
            // One list at a time, so an older list can never arrive after a newer one.
            // A list that was overtaken while the keeper was busy is never sent.
            while let pictures = picturesToKeep {
                picturesToKeep = nil
                await imageKeeper.keepOnly(pictures)
            }
            isTellingImageKeeper = false
        }
    }

    /// Runs `operation` after every operation asked for before it, and returns when it is done.
    ///
    /// The task belongs to the store, not to the caller: cancelling the caller does not stop it.
    private func run(_ operation: @escaping @MainActor () async -> Void) async {
        unfinishedOperations += 1
        let previous = lastOperation
        let task = Task {
            await previous?.value
            await operation()

            unfinishedOperations -= 1
            guard unfinishedOperations == 0 else { return }

            // Nothing is on its way any more, so what is shown must be what is stored.
            // This is also what undoes a change that could not be saved.
            if favourites != storedFavourites {
                favourites = storedFavourites
            }
            if collections != storedCollections {
                collections = storedCollections
            }
            if availability != storageState {
                availability = storageState
            }
            keepPicturesOfStoredFavourites()
        }
        lastOperation = task
        await task.value
    }
}

private extension [PhotoCollection] {
    /// The same collections, none of them holding the photo.
    func without(photoWithID id: Photo.ID) -> [PhotoCollection] {
        map { collection in
            var collection = collection
            collection.photoIDs.remove(id)
            return collection
        }
    }
}
