import Combine

/// Keeps the set of favourite ids in memory, in step with storage.
///
/// A change shows at once and is saved afterwards. The store runs its own saves, one after the other
/// in the order they were asked for: a save goes on when the screen that asked for it has gone, and two
/// quick taps on a heart cannot reach storage in the wrong order.
@MainActor
final class FavouritesStore: FavouritesStoring {
    /// What the screens show: storage as last known, plus the changes still being saved.
    @Published private(set) var favouriteIDs: Set<Photo.ID> = []

    var favouriteIDsPublisher: AnyPublisher<Set<Photo.ID>, Never> { $favouriteIDs.eraseToAnyPublisher() }
    var failures: AnyPublisher<ErrorMessage, Never> { failureSubject.eraseToAnyPublisher() }

    private let failureSubject = PassthroughSubject<ErrorMessage, Never>()
    private let repository: any FavouritesRepository
    /// What storage is known to hold.
    private var storedIDs: Set<Photo.ID> = []
    /// False until storage has been read once without an error.
    private var hasReadStorage = false
    private var lastOperation: Task<Void, Never>?
    private var unfinishedOperations = 0

    init(repository: any FavouritesRepository) {
        self.repository = repository
    }

    func load() async {
        await run { [self] in
            await readStorage()
        }
    }

    func toggle(_ photo: Photo) async {
        let makesFavourite = !favouriteIDs.contains(photo.id)
        favouriteIDs.formSymmetricDifference([photo.id])

        await run { [self] in
            // A read that failed at launch is tried again before the change is saved. Otherwise the
            // favourites from earlier would show as empty hearts until the next launch.
            if !hasReadStorage {
                await readStorage()
            }

            do {
                if makesFavourite {
                    try await repository.add(photo)
                    storedIDs.insert(photo.id)
                } else {
                    try await repository.remove(id: photo.id)
                    storedIDs.remove(photo.id)
                }
            } catch {
                failureSubject.send(.favouriteNotSaved)
            }
        }
    }

    /// A database that cannot be read leaves the set as it is. The next change reports the failure.
    private func readStorage() async {
        guard let ids = try? await repository.favouriteIDs() else { return }

        storedIDs = ids
        hasReadStorage = true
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
            // Nothing is on its way any more, so what is shown must be what is stored.
            // This is also what undoes a change that could not be saved.
            if unfinishedOperations == 0, favouriteIDs != storedIDs {
                favouriteIDs = storedIDs
            }
        }
        lastOperation = task
        await task.value
    }
}
