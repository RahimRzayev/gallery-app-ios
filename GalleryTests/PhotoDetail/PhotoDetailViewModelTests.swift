import Combine
import Foundation
@testable import Gallery
import Testing

@MainActor
@Suite("PhotoDetailViewModel")
struct PhotoDetailViewModelTests {
    private func makePhoto(title: String?, description: String?) -> Photo {
        let sample = Photo.sample(id: "1")
        return Photo(
            id: sample.id,
            title: title,
            description: description,
            size: Photo.PixelSize(width: 4000, height: 3000),
            placeholderColorHex: sample.placeholderColorHex,
            imageURLs: sample.imageURLs,
            author: Photo.Author(name: "Ada Lovelace", username: "ada"),
            likes: 0
        )
    }

    private func makeSUT(
        _ photo: Photo = Photo.sample(id: "1"),
        store: FavouritesStore = FavouritesStore(repository: InMemoryFavouritesRepository())
    ) -> PhotoDetailViewModel {
        PhotoDetailViewModel(photo: photo, favouritesStore: store)
    }

    @Test("the title is the photo's caption, starting with a capital letter")
    func capitalisesTitle() {
        let sut = makeSUT(makePhoto(title: "a lighthouse at dusk", description: nil))

        #expect(sut.content.title == "A lighthouse at dusk")
    }

    @Test("the author is named under the title")
    func namesAuthor() {
        #expect(makeSUT(makePhoto(title: nil, description: nil)).content.subtitle == "by Ada Lovelace")
    }

    @Test("a caption or description that is missing or blank is left out", arguments: [nil, "", "  \n"])
    func leavesOutEmptyTexts(text: String?) {
        let sut = makeSUT(makePhoto(title: text, description: text))

        #expect(sut.content.title == nil)
        #expect(sut.content.description == nil)
    }

    @Test("the description is shown as written, without the space around it")
    func trimsDescription() {
        let sut = makeSUT(makePhoto(title: nil, description: " Taken on the north coast.\n"))

        #expect(sut.content.description == "Taken on the north coast.")
    }

    @Test("the picture keeps the photo's proportions and comes in the detail size, with the grid's size to show first")
    func describesThePicture() {
        let photo = makePhoto(title: nil, description: nil)
        let content = makeSUT(photo).content

        #expect(content.aspectRatio == 4.0 / 3.0)
        #expect(content.imageURL == photo.imageURLs.regular)
        #expect(content.previewURL == photo.imageURLs.small)
        #expect(content.placeholderColorHex == photo.placeholderColorHex)
    }

    @Test("the heart follows the favourites, whichever screen changed them")
    func followsTheFavourites() async {
        let photo = Photo.sample(id: "1")
        let store = FavouritesStore(repository: InMemoryFavouritesRepository())
        let sut = makeSUT(photo, store: store)
        var published: [Bool] = []
        let subscription = sut.isFavouritePublisher.sink { published.append($0) }

        await store.toggle(photo)
        await store.toggle(Photo.sample(id: "2"))
        await store.toggle(photo)

        #expect(published == [false, true, false])
        subscription.cancel()
    }

    @Test("tapping the heart toggles the photo in the favourites")
    func togglesFavourite() async {
        let store = FavouritesStore(repository: InMemoryFavouritesRepository())
        let sut = makeSUT(store: store)

        await sut.toggleFavourite()
        #expect(store.favouriteIDs == ["1"])

        await sut.toggleFavourite()
        #expect(store.favouriteIDs.isEmpty)
    }
}
