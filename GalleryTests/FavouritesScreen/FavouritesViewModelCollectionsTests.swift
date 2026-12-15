import Combine
import Foundation
@testable import Gallery
import Testing

/// What the screen is told about collections, checked with the real store over favourites kept in memory.
@MainActor
@Suite("FavouritesViewModel collections")
struct FavouritesViewModelCollectionsTests {
    private let nature = PhotoCollection(id: UUID(), name: "Nature", photoIDs: ["1", "3"])
    private let people = PhotoCollection(id: UUID(), name: "People")
    private let repository: InMemoryFavouritesRepository
    private let store: FavouritesStore
    private let sut: FavouritesViewModel

    /// Favourites "1", "2", "3"; Nature holds "1" and "3", People is empty.
    init() async {
        repository = InMemoryFavouritesRepository(photos: Photo.samples(1...3), collections: [nature, people])
        store = FavouritesStore(repository: repository)
        sut = FavouritesViewModel(favourites: store, collections: store)
        await store.load()
    }

    @Test("with favourites, the screen gets all of them and the row of collections with \"All\" chosen")
    func startsOnAllFavourites() {
        #expect(
            sut.state == FavouritesViewState(
                content: .photos(Photo.samples(1...3)),
                collectionsBar: FavouriteCollectionsBar(collections: [nature, people], selectedID: nil)
            )
        )
    }

    @Test("without favourites there is no row of collections: there is nothing to sort")
    func hidesTheRowWithoutFavourites() async {
        for id in ["1", "2", "3"] {
            await store.remove(id: id)
        }

        #expect(sut.state == FavouritesViewState(content: .empty, collectionsBar: nil))
    }

    @Test("choosing a collection shows its photos only, in the order of the favourites; \"All\" brings the rest back")
    func filtersByTheChosenCollection() {
        sut.selectCollection(id: nature.id)
        #expect(sut.state.content == .photos([Photo.sample(id: "1"), Photo.sample(id: "3")]))
        #expect(sut.state.collectionsBar?.selectedID == nature.id)
        #expect(sut.photos.map(\.id) == ["1", "3"])

        sut.selectCollection(id: nil)
        #expect(sut.state.content == .photos(Photo.samples(1...3)))
        #expect(sut.state.collectionsBar?.selectedID == nil)
    }

    @Test("a chosen collection without photos is named as empty, and the row of collections stays")
    func namesAnEmptyCollection() {
        sut.selectCollection(id: people.id)

        #expect(sut.state.content == .emptyCollection(name: "People"))
        #expect(
            sut.state.collectionsBar == FavouriteCollectionsBar(collections: [nature, people], selectedID: people.id)
        )
    }

    @Test("a photo put into the chosen collection appears, and one taken out leaves")
    func followsChangesToTheChosenCollection() async {
        sut.selectCollection(id: nature.id)

        await sut.addPhoto(id: "2", toCollection: nature.id)
        #expect(sut.photos.map(\.id) == ["1", "2", "3"])

        await sut.removePhoto(id: "1", fromCollection: nature.id)
        #expect(sut.photos.map(\.id) == ["2", "3"])
    }

    @Test("a favourite removed while its collection is chosen leaves the screen")
    func followsRemovedFavourites() async {
        sut.selectCollection(id: nature.id)

        await sut.remove(id: "1")

        #expect(sut.photos.map(\.id) == ["3"])
    }

    @Test("deleting the chosen collection goes back to all favourites")
    func goesBackToAllWhenTheChosenCollectionIsDeleted() async {
        sut.selectCollection(id: nature.id)

        await sut.deleteCollection(id: nature.id)

        #expect(
            sut.state == FavouritesViewState(
                content: .photos(Photo.samples(1...3)),
                collectionsBar: FavouriteCollectionsBar(collections: [people], selectedID: nil)
            )
        )
    }

    @Test("a new collection joins the row; made for a photo, it holds that photo")
    func createsACollection() async throws {
        await sut.createCollection(named: "Animals", holding: nil)
        await sut.createCollection(named: "Trips", holding: "2")

        let collections = try #require(sut.state.collectionsBar?.collections)
        #expect(collections.map(\.name) == ["Nature", "People", "Animals", "Trips"])
        #expect(collections.map(\.photoIDs) == [["1", "3"], [], [], ["2"]])
        #expect(sut.state.collectionsBar?.selectedID == nil, "the person stays where they were")
    }

    @Test("a renamed collection shows its new name and stays chosen")
    func renamesACollection() async {
        sut.selectCollection(id: people.id)

        await sut.renameCollection(id: people.id, to: "Family")

        #expect(sut.state.content == .emptyCollection(name: "Family"))
        #expect(sut.state.collectionsBar?.selectedID == people.id)
    }
}
