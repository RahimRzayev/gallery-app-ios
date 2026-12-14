import Combine
import Foundation
@testable import Gallery
import Testing

@MainActor
@Suite("FavouritesStore")
struct FavouritesStoreTests {
    private struct StorageFailure: Error {}

    private let photo = Photo.sample(id: "1")

    @Test("the store starts with the favourites that are in storage")
    func loadsStoredFavourites() async {
        let sut = FavouritesStore(repository: InMemoryFavouritesRepository(photos: [photo]))

        await sut.load()

        #expect(sut.favouriteIDs == ["1"])
    }

    @Test("toggling a photo that is not a favourite keeps it, on screen and in storage")
    func toggleAddsAFavourite() async throws {
        let repository = InMemoryFavouritesRepository()
        let sut = FavouritesStore(repository: repository)

        await sut.toggle(photo)

        #expect(sut.favouriteIDs == ["1"])
        #expect(try await repository.favouriteIDs() == ["1"])
    }

    @Test("toggling a favourite forgets it, on screen and in storage")
    func toggleRemovesAFavourite() async throws {
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository)
        await sut.load()

        await sut.toggle(photo)

        #expect(sut.favouriteIDs.isEmpty)
        #expect(try await repository.favouriteIDs().isEmpty)
    }

    @Test("a toggle shows at once, before storage has answered", .timeLimit(.minutes(1)))
    func toggleShowsAtOnce() async {
        let repository = InMemoryFavouritesRepository()
        let sut = FavouritesStore(repository: repository)
        await repository.hold()

        let toggle = Task { await sut.toggle(photo) }
        await repository.waitForCalls()

        #expect(sut.favouriteIDs == ["1"])
        await repository.release()
        await toggle.value
    }

    @Test("two quick toggles reach storage one after the other and end where they started", .timeLimit(.minutes(1)))
    func quickTogglesStayInOrder() async throws {
        let repository = InMemoryFavouritesRepository()
        let sut = FavouritesStore(repository: repository)
        await sut.load()
        await repository.hold()

        let first = Task { await sut.toggle(photo) }
        await repository.waitForCalls(2)
        let second = Task { await sut.toggle(photo) }
        await letStartedTasksRun()
        #expect(await repository.changes == [.add("1")], "the second change waits for the first")

        await repository.release()
        await first.value
        await second.value

        #expect(sut.favouriteIDs.isEmpty)
        #expect(await repository.changes == [.add("1"), .remove("1")])
        #expect(try await repository.favouriteIDs().isEmpty)
    }

    @Test("a toggle made while the favourites are still being read is kept", .timeLimit(.minutes(1)))
    func toggleDuringLoadIsKept() async {
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository)
        await repository.hold()
        let load = Task { await sut.load() }
        await repository.waitForCalls()

        let toggle = Task { await sut.toggle(Photo.sample(id: "2")) }
        await letStartedTasksRun()
        await repository.release()
        await load.value
        await toggle.value

        #expect(sut.favouriteIDs == ["1", "2"])
    }

    @Test("a change that cannot be saved is undone and reported once")
    func failedToggleIsUndone() async {
        let repository = InMemoryFavouritesRepository()
        let sut = FavouritesStore(repository: repository)
        var reported: [ErrorMessage] = []
        let subscription = sut.failures.sink { reported.append($0) }
        await repository.fail(with: StorageFailure())

        await sut.toggle(photo)

        #expect(sut.favouriteIDs.isEmpty)
        #expect(reported == [.favouriteNotSaved])
        subscription.cancel()
    }

    @Test("two toggles that both fail leave the photo as storage has it", .timeLimit(.minutes(1)))
    func failedTogglesEndAtStoredState() async {
        let repository = InMemoryFavouritesRepository()
        let sut = FavouritesStore(repository: repository)
        await repository.fail(with: StorageFailure())
        await repository.hold()

        let first = Task { await sut.toggle(photo) }
        await repository.waitForCalls()
        let second = Task { await sut.toggle(photo) }
        await letStartedTasksRun()
        await repository.release()
        await first.value
        await second.value

        #expect(sut.favouriteIDs.isEmpty)
    }

    @Test("favourites that could not be read at launch are read again before the next change")
    func readsAgainAfterAFailedLoad() async {
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository)
        await repository.fail(with: StorageFailure())
        await sut.load()
        await repository.fail(with: nil)

        await sut.toggle(Photo.sample(id: "2"))

        #expect(sut.favouriteIDs == ["1", "2"])
    }

    @Test("every change of the favourites is published, starting with the current ones")
    func publishesChanges() async {
        let sut = FavouritesStore(repository: InMemoryFavouritesRepository())
        var published: [Set<Photo.ID>] = []
        let subscription = sut.favouriteIDsPublisher.sink { published.append($0) }

        await sut.toggle(photo)
        await sut.toggle(photo)

        #expect(published == [[], ["1"], []])
        subscription.cancel()
    }
}
