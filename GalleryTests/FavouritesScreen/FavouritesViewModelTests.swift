import Combine
@testable import Gallery
import Testing

/// The view model is checked together with the real store, over favourites kept in memory:
/// what matters is what the screen is told when storage answers, fails or changes.
@MainActor
@Suite("FavouritesViewModel")
struct FavouritesViewModelTests {
    private struct StorageFailure: Error {}

    private let stored = Photo.samples(1...3)

    private func makeSUT(
        _ repository: InMemoryFavouritesRepository
    ) -> (sut: FavouritesViewModel, store: FavouritesStore) {
        let store = FavouritesStore(repository: repository)
        return (FavouritesViewModel(favourites: store), store)
    }

    @Test("the screen is told to wait, then gets the favourites, and never hears \"empty\" in between")
    func showsStoredFavourites() async {
        let (sut, store) = makeSUT(InMemoryFavouritesRepository(photos: stored))
        var states: [FavouritesViewState] = []
        let subscription = sut.statePublisher.sink { states.append($0) }

        await store.load()

        #expect(states == [.loading, .photos(stored)])
        subscription.cancel()
    }

    @Test("with nothing stored the screen is told there are no favourites")
    func tellsWhenThereAreNone() async {
        let (sut, store) = makeSUT(InMemoryFavouritesRepository())

        await store.load()

        #expect(sut.state == .empty)
    }

    @Test("storage that cannot be read is explained, not shown as an empty list")
    func explainsUnreadableStorage() async {
        let repository = InMemoryFavouritesRepository(photos: stored)
        await repository.fail(with: StorageFailure())
        let (sut, store) = makeSUT(repository)

        await store.load()

        #expect(sut.state == .unavailable(.favouritesUnavailable))
    }

    @Test("a photo made a favourite on another screen appears first")
    func followsFavouritesMadeElsewhere() async {
        let (sut, store) = makeSUT(InMemoryFavouritesRepository(photos: stored))
        await store.load()

        await store.toggle(Photo.sample(id: "9"))

        #expect(sut.state == .photos([Photo.sample(id: "9")] + stored))
    }

    @Test("removing a favourite takes it off the screen and out of storage")
    func removesAFavourite() async throws {
        let repository = InMemoryFavouritesRepository(photos: stored)
        let (sut, store) = makeSUT(repository)
        await store.load()

        await sut.remove(id: "2")

        #expect(sut.state == .photos([Photo.sample(id: "1"), Photo.sample(id: "3")]))
        #expect(try await repository.allFavourites().map(\.id) == ["1", "3"])
    }

    @Test("the favourites can be paged through as a list, and the list follows changes")
    func offersFavouritesAsAList() async {
        let (sut, store) = makeSUT(InMemoryFavouritesRepository(photos: stored))
        var lists: [[Photo]] = []
        let subscription = sut.photosPublisher.sink { lists.append($0) }

        await store.load()
        await sut.remove(id: "1")

        #expect(sut.photos == Array(stored.dropFirst()))
        #expect(lists == [[], stored, Array(stored.dropFirst())])
        subscription.cancel()
    }
}
