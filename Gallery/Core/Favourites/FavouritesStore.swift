import Combine
import Foundation

/// Keeps the favourites in memory, in step with storage.
///
/// A change shows at once and is saved afterwards. The store runs its own saves, one after the other
/// in the order they were asked for: a save goes on when the screen that asked for it has gone, and two
/// quick taps on a heart cannot reach storage in the wrong order.
@MainActor
final class FavouritesStore: FavouritesStoring, FavouritesListing {
    /// What the screens show: storage as last known, plus the changes still being saved. Newest first.
    @Published private(set) var favourites: [Photo] = []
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
    var failures: AnyPublisher<ErrorMessage, Never> { failureSubject.eraseToAnyPublisher() }

    private let failureSubject = PassthroughSubject<ErrorMessage, Never>()
    private let repository: any FavouritesRepository
    private let imageKeeper: (any ImageKeeping)?
    /// The newest list of pictures to keep that the image keeper has not been given yet.
    private var picturesToKeep: [URL]?
    private var isTellingImageKeeper = false
    /// What storage is known to hold, in its order.
    private var storedFavourites: [Photo] = []
    /// What the last attempt to read storage ended in.
    private var storageState = FavouritesAvailability.loading
    private var lastOperation: Task<Void, Never>?
    private var unfinishedOperations = 0

    /// - Parameter imageKeeper: Keeps the pictures of the favourites on the device, so they can be
    ///   looked at offline. Without one, the pictures are only as lasting as the image cache.
    init(repository: any FavouritesRepository, imageKeeper: (any ImageKeeping)? = nil) {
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
        await save { [self] in
            try await repository.remove(id: id)
            storedFavourites.removeAll { $0.id == id }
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
    private func save(_ change: @escaping @MainActor () async throws -> Void) async {
        await run { [self] in
            // A read that failed at launch is tried again before the change is saved. Otherwise the
            // favourites from earlier would show as empty hearts until the next launch.
            if storageState != .available {
                await readStorage()
            }

            do {
                try await change()
            } catch {
                failureSubject.send(.favouriteNotSaved)
            }
        }
    }

    /// A database that cannot be read leaves the list as it is. The next change tries again.
    private func readStorage() async {
        guard let stored = try? await repository.allFavourites() else {
            storageState = .unavailable
            return
        }

        storedFavourites = stored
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
            if availability != storageState {
                availability = storageState
            }
            keepPicturesOfStoredFavourites()
        }
        lastOperation = task
        await task.value
    }
}
