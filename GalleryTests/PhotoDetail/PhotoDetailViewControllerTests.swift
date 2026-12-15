@testable import Gallery
import Testing
import UIKit

/// Checks that the page is wired to its view model and to the image loader, and how it lays itself out.
@MainActor
@Suite("PhotoDetailViewController")
struct PhotoDetailViewControllerTests {
    private let photo = Photo(
        id: "1",
        title: "a lighthouse at dusk",
        description: "Taken on the north coast.",
        size: Photo.PixelSize(width: 4000, height: 3000),
        placeholderColorHex: "#808080",
        imageURLs: Photo.sample(id: "1").imageURLs,
        author: Photo.Author(name: "Ada Lovelace", username: "ada"),
        likes: 0
    )
    private let repository = InMemoryFavouritesRepository()

    private func makeSUT(
        _ photo: Photo,
        store: FavouritesStore? = nil,
        imageLoader: ImageLoaderStub = ImageLoaderStub()
    ) -> PhotoDetailViewController {
        let store = store ?? FavouritesStore(repository: repository)
        let sut = PhotoDetailViewController(
            viewModel: PhotoDetailViewModel(photo: photo, favouritesStore: store),
            imageLoader: imageLoader
        )
        sut.loadViewIfNeeded()
        return sut
    }

    private func tapHeart(of sut: PhotoDetailViewController) {
        sut.favouriteButton.sendActions(for: .primaryActionTriggered)
    }

    /// Puts the page on screen with the safe area cut in on both sides, as on an iPhone held sideways.
    /// A screen outside a window has no safe area at all, so this needs a real window.
    private func showWithSideInsets(_ sut: PhotoDetailViewController) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        sut.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 62, bottom: 0, right: 62)
        window.rootViewController = sut
        window.isHidden = false
        window.layoutIfNeeded()
        return window
    }

    private func pictureFrame(of sut: PhotoDetailViewController) -> CGRect {
        sut.imageView.convert(sut.imageView.bounds, to: sut.view)
    }

    @Test("the page shows the photo's title, its author and its description")
    func showsTexts() {
        let sut = makeSUT(photo)

        #expect(sut.titleLabel.text == "A lighthouse at dusk")
        #expect(sut.subtitleLabel.text == "by Ada Lovelace")
        #expect(sut.descriptionLabel.text == "Taken on the north coast.")
    }

    @Test("VoiceOver reads the caption once: the picture is announced as a photo, the title carries the caption")
    func readsTheCaptionOnce() {
        let sut = makeSUT(photo)

        #expect(sut.imageView.accessibilityLabel == "Photo")
        #expect(sut.titleLabel.accessibilityTraits.contains(.header))
    }

    @Test("the whole touch target of the heart takes taps, also the part beyond the text margin")
    func heartTakesTapsEverywhere() {
        let sut = makeSUT(photo)
        // Outside a window a screen has no margins. These are the ones an iPhone gives it.
        sut.viewRespectsSystemMinimumLayoutMargins = false
        sut.view.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
        sut.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        sut.view.layoutIfNeeded()

        let target = sut.favouriteButton.convert(sut.favouriteButton.bounds, to: sut.view).insetBy(dx: 1, dy: 1)
        let corners = [
            CGPoint(x: target.minX, y: target.minY),
            CGPoint(x: target.maxX, y: target.minY),
            CGPoint(x: target.minX, y: target.maxY),
            CGPoint(x: target.maxX, y: target.maxY)
        ]

        #expect(target.width >= 42 && target.height >= 42)
        #expect(target.maxX > 393 - 16, "the target reaches past the margin the heart itself sits on")
        for corner in corners {
            #expect(sut.view.hitTest(corner, with: nil) === sut.favouriteButton, "no tap at \(corner)")
        }
    }

    @Test("held sideways, the page has no room to slide left or right and the picture is in the middle")
    func cannotSlideSidewaysInLandscape() throws {
        let sut = makeSUT(photo)
        let window = try showWithSideInsets(sut)
        defer { window.isHidden = true }

        let scrollView = sut.scrollView
        let insets = scrollView.adjustedContentInset
        try #require(insets.left == 62 && insets.right == 62, "the test must give the page side insets")
        // Half a point of slack: Auto Layout rounds positions to whole pixels.
        #expect(abs(scrollView.contentSize.width + insets.left + insets.right - scrollView.bounds.width) < 0.5)
        #expect(abs(pictureFrame(of: sut).midX - sut.view.bounds.midX) < 0.5)
    }

    /// A page laid out at an iPhone's size, with a picture in it.
    private func makeLaidOutSUT() -> PhotoDetailViewController {
        let sut = makeSUT(photo)
        sut.imageView.image = UIImage()
        sut.view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        sut.view.layoutIfNeeded()
        return sut
    }

    @Test("while the picture is zoomed in the page keeps still, and scrolls again once it is whole")
    func pageKeepsStillWhileZoomed() {
        let sut = makeLaidOutSUT()

        sut.zoomView.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)
        #expect(sut.scrollView.isScrollEnabled == false)

        sut.zoomView.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)
        #expect(sut.scrollView.isScrollEnabled)
    }

    @Test("a zoomed page turned on its side shows the whole picture and scrolls again")
    func pageScrollsAgainAfterResizingWhileZoomed() {
        let sut = makeLaidOutSUT()
        sut.zoomView.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)

        sut.view.frame = CGRect(x: 0, y: 0, width: 874, height: 402)
        sut.view.layoutIfNeeded()

        #expect(sut.zoomView.isZoomedIn == false)
        #expect(sut.scrollView.isScrollEnabled)
    }

    @Test("asked for the whole picture, a zoomed page shows it and scrolls again")
    func showsTheWholePictureWhenAsked() {
        let sut = makeLaidOutSUT()
        sut.zoomView.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)

        sut.showWholePicture()

        #expect(sut.zoomView.isZoomedIn == false)
        #expect(sut.scrollView.isScrollEnabled)
    }

    @Test("a photo without a title or a description leaves their places out")
    func hidesMissingTexts() {
        let sample = Photo.sample(id: "1")
        let bare = Photo(
            id: "1",
            title: nil,
            description: nil,
            size: sample.size,
            placeholderColorHex: nil,
            imageURLs: sample.imageURLs,
            author: sample.author,
            likes: 0
        )

        let sut = makeSUT(bare)

        #expect(sut.titleLabel.isHidden)
        #expect(sut.descriptionLabel.isHidden)
    }

    @Test("the heart is filled for a photo that is a favourite already")
    func showsStoredFavourite() async {
        let store = FavouritesStore(repository: InMemoryFavouritesRepository(photos: [photo]))
        await store.load()

        let sut = makeSUT(photo, store: store)

        #expect(sut.favouriteButton.isSelected)
    }

    @Test("tapping the heart makes the photo a favourite, and tapping again undoes it", .timeLimit(.minutes(1)))
    func heartTogglesFavourite() async throws {
        let sut = makeSUT(photo)

        tapHeart(of: sut)
        await waitUntil { sut.favouriteButton.isSelected }
        await repository.waitForChanges(1)
        #expect(try await repository.allFavourites().map(\.id) == ["1"])

        tapHeart(of: sut)
        await waitUntil { !sut.favouriteButton.isSelected }
        await repository.waitForChanges(2)
        #expect(try await repository.allFavourites().isEmpty)
    }

    @Test("a heart tapped just before the page goes away is still saved", .timeLimit(.minutes(1)))
    func savesAfterThePageHasGone() async throws {
        await repository.hold()
        var sut: PhotoDetailViewController? = makeSUT(photo)
        weak var page = sut
        if let sut {
            tapHeart(of: sut)
        }
        await repository.waitForCalls()

        sut = nil
        // The wait fails the test by its time limit if something still holds on to the page.
        await waitUntil { page == nil }
        await repository.release()
        await letStartedTasksRun()

        #expect(await repository.changes == [.add("1")])
        #expect(try await repository.allFavourites().map(\.id) == ["1"])
    }

    @Test("the grid's picture is there at once, then the detail-sized one replaces it", .timeLimit(.minutes(1)))
    func showsPreviewThenFullImage() async {
        let preview = UIImage.solid(.red)
        let fullImage = UIImage.solid(.blue)
        let sut = makeSUT(photo, imageLoader: ImageLoaderStub(
            cachedImages: [photo.imageURLs.small: preview],
            loadedImages: [photo.imageURLs.regular: fullImage]
        ))

        #expect(sut.imageView.image === preview)
        await waitUntil { sut.imageView.image === fullImage }
        #expect(sut.imageFailureView.isHidden)
    }

    @Test("a detail-sized picture that is in memory already is shown without loading")
    func showsCachedFullImage() {
        let fullImage = UIImage.solid(.blue)

        let sut = makeSUT(photo, imageLoader: ImageLoaderStub(cachedImages: [photo.imageURLs.regular: fullImage]))

        #expect(sut.imageView.image === fullImage)
    }

    @Test("when the detail-sized picture cannot load, the smaller one is shown instead", .timeLimit(.minutes(1)))
    func fallsBackToTheSmallerPicture() async {
        let preview = UIImage.solid(.red)
        let sut = makeSUT(photo, imageLoader: ImageLoaderStub(
            loadedImages: [photo.imageURLs.small: preview],
            failsUnlistedURLs: true
        ))

        await waitUntil { sut.imageView.image === preview }

        #expect(sut.imageFailureView.isHidden)
    }

    @Test("when no picture can be loaded, the page says so and offers another try", .timeLimit(.minutes(1)))
    func explainsAMissingPicture() async {
        let sut = makeSUT(photo, imageLoader: ImageLoaderStub(failsUnlistedURLs: true))

        await waitUntil { !sut.imageFailureView.isHidden }

        #expect(sut.imageView.image == nil)
    }
}
