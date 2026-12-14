@testable import Gallery
import Testing
import UIKit

@MainActor
@Suite("PhotoCell")
struct PhotoCellTests {
    private let photo = Photo.sample(id: "1")
    private let sut = PhotoCell(frame: CGRect(x: 0, y: 0, width: 130, height: 130))

    @Test("a favourite carries a heart, any other photo does not")
    func marksAFavourite() {
        sut.configure(with: photo, isFavourite: true, imageLoader: ImageLoaderStub())
        #expect(sut.showsFavouriteBadge)

        sut.prepareForReuse()
        sut.configure(with: Photo.sample(id: "2"), isFavourite: false, imageLoader: ImageLoaderStub())
        #expect(!sut.showsFavouriteBadge)
    }

    @Test("a cell told about the same photo again follows the change of its heart")
    func followsAChangedHeart() {
        sut.configure(with: photo, isFavourite: false, imageLoader: ImageLoaderStub())

        sut.configure(with: photo, isFavourite: true, imageLoader: ImageLoaderStub())

        #expect(sut.showsFavouriteBadge)
    }

    @Test("VoiceOver hears that a photo is a favourite")
    func tellsVoiceOver() {
        sut.configure(with: photo, isFavourite: true, imageLoader: ImageLoaderStub())
        #expect(sut.accessibilityValue == "Favourite")

        sut.configure(with: photo, isFavourite: false, imageLoader: ImageLoaderStub())
        #expect(sut.accessibilityValue == nil)
    }
}
