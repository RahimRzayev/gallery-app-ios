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

    @Test("the favourites are listed as storage has them, and a new one goes first")
    func listsFavouritesNewestFirst() async {
        let stored = Photo.samples(1...2)
        let sut = FavouritesStore(repository: InMemoryFavouritesRepository(photos: stored))
        await sut.load()

        await sut.toggle(Photo.sample(id: "3"))

        #expect(sut.favourites == [Photo.sample(id: "3")] + stored)
    }

    @Test("a favourite that could not be removed comes back in its old place")
    func failedRemovalRestoresThePlace() async {
        let stored = Photo.samples(1...3)
        let repository = InMemoryFavouritesRepository(photos: stored)
        let sut = FavouritesStore(repository: repository)
        await sut.load()
        await repository.fail(with: StorageFailure())

        await sut.remove(id: "2")

        #expect(sut.favourites == stored)
    }

    @Test("removing takes a favourite away, and removing it a second time changes nothing")
    func removalHappensOnce() async {
        let repository = InMemoryFavouritesRepository(photos: Photo.samples(1...2))
        let sut = FavouritesStore(repository: repository)
        await sut.load()

        await sut.remove(id: "1")
        await sut.remove(id: "1")

        #expect(sut.favourites == [Photo.sample(id: "2")])
        #expect(await repository.changes == [.remove("1")])
    }

    @Test("the store says whether the favourites are still being read, were read, or cannot be read")
    func tellsWhetherFavouritesCanBeRead() async {
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository)
        #expect(sut.availability == .loading)

        await repository.fail(with: StorageFailure())
        await sut.load()
        #expect(sut.availability == .unavailable)

        await repository.fail(with: nil)
        await sut.load()
        #expect(sut.availability == .available)
        #expect(sut.favourites == [photo])
    }

    @Test("\"read\" is said once the list is in step with storage, whatever was tapped", .timeLimit(.minutes(1)))
    func saysReadOnlyWhenTheListIsInStep() async {
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository)
        var listsWhenRead: [[Photo]] = []
        let subscription = sut.availabilityPublisher.sink { availability in
            if availability == .available {
                listsWhenRead.append(sut.favourites)
            }
        }
        await repository.hold()
        let load = Task { await sut.load() }
        await repository.waitForCalls()

        // Hearted and un-hearted again while the read is running: the list is empty for a moment.
        let other = Photo.sample(id: "2")
        let adding = Task { await sut.toggle(other) }
        await letStartedTasksRun()
        let removing = Task { await sut.toggle(other) }
        await letStartedTasksRun()
        await repository.release()
        await load.value
        await adding.value
        await removing.value

        #expect(listsWhenRead == [[photo]], "never \"read\" over an empty list while storage holds a favourite")
        subscription.cancel()
    }

    @Test("the pictures of the stored favourites are kept, and again after each change", .timeLimit(.minutes(1)))
    func keepsPicturesOfStoredFavourites() async {
        let keeper = ImageKeeperSpy()
        let sut = FavouritesStore(repository: InMemoryFavouritesRepository(photos: [photo]), imageKeeper: keeper)
        let second = Photo.sample(id: "2")

        await sut.load()
        await keeper.waitForCalls(1)
        await sut.toggle(second)
        await keeper.waitForCalls(2)
        await sut.toggle(photo)
        await keeper.waitForCalls(3)

        let picturesOfFirst: Set = [photo.imageURLs.small, photo.imageURLs.regular]
        let picturesOfSecond: Set = [second.imageURLs.small, second.imageURLs.regular]
        #expect(await keeper.keptSets == [picturesOfFirst, picturesOfFirst.union(picturesOfSecond), picturesOfSecond])
    }

    @Test("the keeper is told one list at a time, in the order of the changes", .timeLimit(.minutes(1)))
    func tellsTheKeeperInOrder() async {
        let keeper = ImageKeeperSpy()
        let sut = FavouritesStore(repository: InMemoryFavouritesRepository(), imageKeeper: keeper)
        await keeper.hold()
        await sut.load()
        await keeper.waitForCalls(1)

        await sut.toggle(photo)
        await letStartedTasksRun()
        #expect(await keeper.keptSets.count == 1, "the second list waits for the first to be dealt with")

        await keeper.release()
        await keeper.waitForCalls(2)
        #expect(await keeper.keptSets == [[], [photo.imageURLs.small, photo.imageURLs.regular]])
    }

    @Test(
        "the list is sent again after every change, so a picture that could not be fetched gets another try",
        .timeLimit(.minutes(1))
    )
    func tellsTheKeeperAgainAfterEveryChange() async {
        let keeper = ImageKeeperSpy()
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository, imageKeeper: keeper)
        await sut.load()
        await keeper.waitForCalls(1)
        await repository.fail(with: StorageFailure())

        await sut.toggle(Photo.sample(id: "2"))
        await keeper.waitForCalls(2)

        let pictures: Set = [photo.imageURLs.small, photo.imageURLs.regular]
        #expect(await keeper.keptSets == [pictures, pictures], "the change failed, so the list is the same")
    }

    @Test("when storage cannot be read, no kept picture is given up")
    func keepsEverythingWhileStorageIsUnreadable() async {
        let keeper = ImageKeeperSpy()
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository, imageKeeper: keeper)
        await repository.fail(with: StorageFailure())

        await sut.load()
        await sut.toggle(Photo.sample(id: "2"))
        await letStartedTasksRun()

        #expect(await keeper.keptSets.isEmpty)
    }

    @Test("toggling a photo that is not a favourite keeps it, on screen and in storage")
    func toggleAddsAFavourite() async throws {
        let repository = InMemoryFavouritesRepository()
        let sut = FavouritesStore(repository: repository)

        await sut.toggle(photo)

        #expect(sut.favouriteIDs == ["1"])
        #expect(try await repository.allFavourites().map(\.id) == ["1"])
    }

    @Test("toggling a favourite forgets it, on screen and in storage")
    func toggleRemovesAFavourite() async throws {
        let repository = InMemoryFavouritesRepository(photos: [photo])
        let sut = FavouritesStore(repository: repository)
        await sut.load()

        await sut.toggle(photo)

        #expect(sut.favouriteIDs.isEmpty)
        #expect(try await repository.allFavourites().isEmpty)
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
        #expect(try await repository.allFavourites().isEmpty)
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
