import Combine
import Foundation
@testable import Gallery
import Testing

/// The store's part in collections: a change shows at once, is saved in its turn, and is undone when
/// saving fails. The rules of storage itself are in `FavouriteCollectionsRepositoryTests`.
@MainActor
@Suite("FavouritesStore collections")
struct FavouritesStoreCollectionsTests {
    private struct StorageFailure: Error {}

    private let nature = PhotoCollection(id: UUID(), name: "Nature", photoIDs: ["1"])
    private let people = PhotoCollection(id: UUID(), name: "People", photoIDs: ["1", "2"])
    private let repository: InMemoryFavouritesRepository
    private let sut: FavouritesStore

    /// Storage holds favourites "1", "2", "3"; Nature holds "1" and People holds "1" and "2".
    init() async {
        repository = InMemoryFavouritesRepository(photos: Photo.samples(1...3), collections: [nature, people])
        sut = FavouritesStore(repository: repository)
        await sut.load()
    }

    @Test("the store starts with the collections that are in storage")
    func loadsStoredCollections() {
        #expect(sut.collections == [nature, people])
    }

    @Test("a new collection is empty, goes last, and is saved under the name without the space around it")
    func createsACollection() async throws {
        let id = try #require(await sut.createCollection(named: "  Animals \n"))

        #expect(sut.collections == [nature, people, PhotoCollection(id: id, name: "Animals")])
        #expect(await repository.changes == [.createCollection("Animals")])
        #expect(try await repository.allCollections() == sut.collections)
    }

    @Test("a name of nothing but space makes no collection and renames none")
    func ignoresAnEmptyName() async {
        let id = await sut.createCollection(named: "   ")
        await sut.renameCollection(id: nature.id, to: "\n")

        #expect(id == nil)
        #expect(sut.collections == [nature, people])
        #expect(await repository.changes.isEmpty)
    }

    @Test("a collection can be renamed and deleted; deleting it keeps the favourites")
    func renamesAndDeletes() async throws {
        await sut.renameCollection(id: nature.id, to: "Outdoors")
        #expect(sut.collections.map(\.name) == ["Outdoors", "People"])

        await sut.deleteCollection(id: people.id)
        #expect(sut.collections == [PhotoCollection(id: nature.id, name: "Outdoors", photoIDs: ["1"])])
        #expect(sut.favourites == Photo.samples(1...3))
        #expect(await repository.changes == [.renameCollection("Outdoors"), .deleteCollection(people.id)])
        #expect(try await repository.allCollections() == sut.collections)
    }

    @Test("a favourite can be put into a collection and taken out again")
    func movesAPhotoInAndOut() async throws {
        await sut.addPhoto(id: "3", toCollection: nature.id)
        #expect(sut.collections.first?.photoIDs == ["1", "3"])

        await sut.removePhoto(id: "1", fromCollection: nature.id)
        #expect(sut.collections.first?.photoIDs == ["3"])
        #expect(sut.favouriteIDs == ["1", "2", "3"])
        #expect(try await repository.allCollections() == sut.collections)
    }

    @Test("a photo that is no favourite, or a collection that is not there, is left alone without asking storage")
    func ignoresWhatIsNotThere() async {
        await sut.addPhoto(id: "not a favourite", toCollection: nature.id)
        await sut.addPhoto(id: "1", toCollection: UUID())
        await sut.removePhoto(id: "1", fromCollection: UUID())
        await sut.renameCollection(id: UUID(), to: "Nothing")
        await sut.deleteCollection(id: UUID())

        #expect(sut.collections == [nature, people])
        #expect(await repository.changes.isEmpty)
    }

    @Test("a change shows at once, before storage has answered", .timeLimit(.minutes(1)))
    func showsAChangeAtOnce() async {
        await repository.hold()

        let saving = Task { await sut.addPhoto(id: "3", toCollection: nature.id) }
        await repository.waitForCalls(3)

        #expect(sut.collections.first?.photoIDs == ["1", "3"])
        await repository.release()
        await saving.value
    }

    @Test("a photo that stops being a favourite leaves its collections at once", .timeLimit(.minutes(1)))
    func removedFavouriteLeavesAtOnce() async {
        await repository.hold()

        let removing = Task { await sut.remove(id: "1") }
        await repository.waitForCalls(3)

        #expect(sut.collections.map(\.photoIDs) == [[], ["2"]])
        await repository.release()
        await removing.value
    }

    @Test("a photo whose heart could not be saved is in no collection afterwards", .timeLimit(.minutes(1)))
    func unsavedFavouriteIsInNoCollection() async throws {
        let photo = try #require(Photo.samples(9...9).first)
        await repository.fail(with: StorageFailure(), onlyOn: .add(photo.id))
        await repository.hold()

        // The heart shows at once, so the photo can be sorted before storage has refused it.
        let hearting = Task { await sut.toggle(photo) }
        await repository.waitForChanges(1)
        let sorting = Task { await sut.addPhoto(id: photo.id, toCollection: nature.id) }
        while sut.collections.first?.photoIDs.contains(photo.id) != true, !Task.isCancelled {
            await Task.yield()
        }
        await repository.release()
        await hearting.value
        await sorting.value
        #expect(sut.collections == [nature, people])

        // Hearted again and saved this time, it comes back as a favourite and nothing more.
        await repository.fail(with: nil)
        await sut.toggle(photo)
        #expect(sut.favouriteIDs.contains(photo.id))
        #expect(sut.collections == [nature, people])
    }

    @Test("a change that could not be saved is undone and reported")
    func undoesAFailedChange() async {
        var reported: [ErrorMessage] = []
        let subscription = sut.failures.sink { reported.append($0) }
        await repository.fail(with: StorageFailure())

        await sut.createCollection(named: "Animals")
        await sut.renameCollection(id: nature.id, to: "Outdoors")
        await sut.deleteCollection(id: people.id)
        await sut.addPhoto(id: "3", toCollection: nature.id)
        await sut.removePhoto(id: "1", fromCollection: nature.id)

        #expect(sut.collections == [nature, people])
        #expect(reported == Array(repeating: .collectionNotSaved, count: 5))
        subscription.cancel()
    }

    @Test("a photo that stops being a favourite leaves every collection, and comes back in none")
    func removedFavouriteLeavesItsCollections() async throws {
        await sut.remove(id: "1")

        #expect(sut.collections.map(\.photoIDs) == [[], ["2"]])
        #expect(try await repository.allCollections() == sut.collections)

        await sut.toggle(Photo.sample(id: "1"))
        #expect(sut.collections.map(\.photoIDs) == [[], ["2"]])
    }

    @Test("a favourite that could not be removed comes back, and comes back into its collections")
    func failedRemovalRestoresTheCollections() async {
        await repository.fail(with: StorageFailure())

        await sut.remove(id: "1")

        #expect(sut.favourites == Photo.samples(1...3))
        #expect(sut.collections == [nature, people])
    }

    @Test("collections that cannot be read make the favourites unavailable, not empty")
    func unreadableCollectionsAreNotEmpty() async {
        let repository = InMemoryFavouritesRepository(photos: Photo.samples(1...3), collections: [nature])
        let sut = FavouritesStore(repository: repository)
        // The favourites themselves can be read: only the collections cannot.
        await repository.fail(with: StorageFailure(), onlyOn: .allCollections)

        await sut.load()

        #expect(sut.availability == .unavailable)
    }
}
