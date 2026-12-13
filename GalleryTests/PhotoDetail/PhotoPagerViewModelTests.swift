import Combine
@testable import Gallery
import Testing

@MainActor
@Suite("PhotoPagerViewModel")
struct PhotoPagerViewModelTests {
    private struct StorageFailure: Error {}

    private let source = PhotoListSourceStub(photos: Photo.samples(1...3))

    private func makeSUT(
        startID: Photo.ID,
        favouritesStore: FavouritesStore = FavouritesStore(repository: InMemoryFavouritesRepository())
    ) -> PhotoPagerViewModel {
        PhotoPagerViewModel(source: source, startID: startID, favouritesStore: favouritesStore)
    }

    @Test("the pager opens on the photo that was tapped")
    func opensOnTheTappedPhoto() {
        #expect(makeSUT(startID: "2").currentPhoto == Photo.sample(id: "2"))
    }

    @Test("the photos before and after a photo are its neighbours in the list")
    func findsNeighbours() {
        let sut = makeSUT(startID: "2")

        #expect(sut.photo(before: Photo.sample(id: "2")) == Photo.sample(id: "1"))
        #expect(sut.photo(after: Photo.sample(id: "2")) == Photo.sample(id: "3"))
    }

    @Test("the first photo has nothing before it and the last has nothing after it")
    func stopsAtTheEnds() {
        let sut = makeSUT(startID: "1")

        #expect(sut.photo(before: Photo.sample(id: "1")) == nil)
        #expect(sut.photo(after: Photo.sample(id: "3")) == nil)
    }

    @Test("when the list grows, the last photo gets a next one and the screen is told to look again")
    func followsAGrowingList() {
        let sut = makeSUT(startID: "3")
        var changes = 0
        let subscription = sut.neighboursChanged.sink { changes += 1 }

        source.photos = Photo.samples(1...6)

        #expect(sut.photo(after: Photo.sample(id: "3")) == Photo.sample(id: "4"))
        #expect(changes == 1)
        subscription.cancel()
    }

    @Test("showing a photo makes it the current one and reports its place in the list")
    func reportsShownPhoto() {
        let sut = makeSUT(startID: "1")
        var displayedIndexes: [Int] = []
        sut.onDisplayPhoto = { displayedIndexes.append($0) }

        sut.didShow(Photo.sample(id: "3"))

        #expect(sut.currentPhoto == Photo.sample(id: "3"))
        #expect(displayedIndexes == [2])
    }

    @Test("a favourite that could not be saved is passed on to be shown")
    func passesOnFailedSaves() async {
        let repository = InMemoryFavouritesRepository()
        await repository.fail(with: StorageFailure())
        let store = FavouritesStore(repository: repository)
        let sut = makeSUT(startID: "1", favouritesStore: store)
        var reported: [ErrorMessage] = []
        let subscription = sut.failures.sink { reported.append($0) }

        await store.toggle(Photo.sample(id: "1"))

        #expect(reported == [.favouriteNotSaved])
        subscription.cancel()
    }
}
