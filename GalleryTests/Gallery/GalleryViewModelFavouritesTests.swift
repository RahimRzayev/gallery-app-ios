@testable import Gallery
import Testing

@MainActor
@Suite("GalleryViewModel: favourites")
struct GalleryViewModelFavouritesTests {
    @Test("the gallery knows which photos are favourites, also after its list is replaced or a heart changes")
    func followsFavourites() async {
        let store = FavouritesStore(repository: InMemoryFavouritesRepository(photos: [Photo.sample(id: "2")]))
        let sut = GalleryViewModel(
            photoService: PhotoServiceStub(pages: [1: Photo.samples(1...30), 2: Photo.samples(31...60)]),
            favourites: store
        )

        await store.load()
        #expect(sut.state.favouriteIDs == ["2"])

        await sut.loadFirstPage()
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        #expect(sut.state.favouriteIDs == ["2"], "a new list and a new page keep the favourites")

        await store.toggle(Photo.sample(id: "3"))
        #expect(sut.state.favouriteIDs == ["2", "3"])
    }
}
