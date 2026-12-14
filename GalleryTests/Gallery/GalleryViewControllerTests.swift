@testable import Gallery
import Testing
import UIKit

/// Checks that the screen is wired to its view model: what the view model describes reaches the grid,
/// and what happens in the grid reaches the view model.
@MainActor
@Suite("GalleryViewController")
struct GalleryViewControllerTests {
    private func makeSUT(
        _ service: PhotoServiceStub,
        favourites: FavouritesStore = .withoutFavourites()
    ) -> GalleryViewController {
        let sut = GalleryViewController(
            viewModel: GalleryViewModel(photoService: service, favourites: favourites),
            imageLoader: ImageLoaderStub()
        )
        sut.loadViewIfNeeded()
        return sut
    }

    private func cell(_ item: Int, in sut: GalleryViewController) -> PhotoCell? {
        sut.collectionView.cellForItem(at: IndexPath(item: item, section: 0)) as? PhotoCell
    }

    @Test("a photo that becomes a favourite gets a heart on its thumbnail, and loses it again", .timeLimit(.minutes(1)))
    func marksFavourites() async throws {
        let store = FavouritesStore(repository: InMemoryFavouritesRepository())
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...3)]), favourites: store)
        sut.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        await waitUntil { sut.collectionView.numberOfSections == 1 }
        sut.view.layoutIfNeeded()
        #expect(try #require(cell(1, in: sut)).showsFavouriteBadge == false)

        await store.toggle(Photo.sample(id: "2"))
        sut.view.layoutIfNeeded()
        #expect(try #require(cell(1, in: sut)).showsFavouriteBadge)
        #expect(try #require(cell(0, in: sut)).showsFavouriteBadge == false)

        await store.toggle(Photo.sample(id: "2"))
        sut.view.layoutIfNeeded()
        #expect(try #require(cell(1, in: sut)).showsFavouriteBadge == false)
    }

    @Test("favourites from earlier that are not in the feed leave the grid as it is", .timeLimit(.minutes(1)))
    func ignoresFavouritesOutsideTheFeed() async {
        let store = FavouritesStore(repository: InMemoryFavouritesRepository(photos: [Photo.sample(id: "99")]))
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...3)]), favourites: store)
        await waitUntil { sut.collectionView.numberOfSections == 1 }

        await store.load()
        await store.remove(id: "99")

        #expect(sut.collectionView.numberOfItems(inSection: 0) == 3)
    }

    /// The grid with one page of photos, on a screen that shows only its first rows.
    private func loadedGrid() async -> GalleryViewController {
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...30)]))
        sut.view.frame = CGRect(x: 0, y: 0, width: 393, height: 600)
        await waitUntil { sut.collectionView.numberOfSections == 1 }
        sut.view.layoutIfNeeded()
        return sut
    }

    private func frame(ofItem item: Int, in sut: GalleryViewController) -> CGRect {
        sut.collectionView.layoutAttributesForItem(at: IndexPath(item: item, section: 0))?.frame ?? .null
    }

    private func isInView(item: Int, of sut: GalleryViewController) -> Bool {
        sut.collectionView.bounds.intersects(frame(ofItem: item, in: sut))
    }

    @Test("a photo noted while the grid is covered is scrolled to when the grid comes back", .timeLimit(.minutes(1)))
    func revealsAPhotoOnReturn() async {
        let sut = await loadedGrid()

        sut.revealOnReturn(photoWithID: "30")
        #expect(isInView(item: 29, of: sut) == false, "the grid does not move while it is covered")

        sut.viewIsAppearing(false)
        #expect(isInView(item: 29, of: sut))
    }

    @Test("the grid is scrolled for the size it has when it comes back", .timeLimit(.minutes(1)))
    func revealsForTheSizeOnReturn() async {
        let sut = await loadedGrid()
        sut.revealOnReturn(photoWithID: "30")

        // The device was turned while the detail screen was on top.
        sut.view.frame = CGRect(x: 0, y: 0, width: 852, height: 320)
        sut.view.layoutIfNeeded()
        sut.viewIsAppearing(false)

        #expect(sut.collectionView.bounds.contains(frame(ofItem: 29, in: sut)))
    }

    @Test("a photo in view, or one the grid does not hold, leaves the grid where it is", .timeLimit(.minutes(1)))
    func leavesTheGridForAPhotoInView() async {
        let sut = await loadedGrid()
        sut.collectionView.contentOffset.y = 40

        for id in ["5", "999"] {
            sut.revealOnReturn(photoWithID: id)
            sut.viewIsAppearing(false)
        }

        #expect(sut.collectionView.contentOffset.y == 40)
    }

    /// The grid scrolled so that its first row shows only under a bar 100 points tall.
    private func gridWithFirstRowUnderABar() async -> GalleryViewController {
        let sut = await loadedGrid()
        sut.collectionView.contentInset.top = 100
        sut.collectionView.contentOffset.y = 50
        return sut
    }

    @Test("a photo that was tapped under a bar stays where it was tapped", .timeLimit(.minutes(1)))
    func leavesATappedPhotoUnderABar() async {
        let sut = await gridWithFirstRowUnderABar()

        sut.collectionView(sut.collectionView, didSelectItemAt: IndexPath(item: 0, section: 0))
        sut.revealOnReturn(photoWithID: "1")
        sut.viewIsAppearing(false)

        #expect(sut.collectionView.contentOffset.y == 50)
    }

    @Test("a photo reached by swiping is brought out from under a bar", .timeLimit(.minutes(1)))
    func revealsASwipedToPhotoUnderABar() async {
        let sut = await gridWithFirstRowUnderABar()

        sut.collectionView(sut.collectionView, didSelectItemAt: IndexPath(item: 29, section: 0))
        sut.revealOnReturn(photoWithID: "1")
        sut.viewIsAppearing(false)

        #expect(sut.collectionView.contentOffset.y < 50)
        let clearOfTheBar = sut.collectionView.bounds.inset(by: sut.collectionView.adjustedContentInset)
        #expect(clearOfTheBar.contains(frame(ofItem: 0, in: sut)))
    }

    private func unavailableText(of sut: GalleryViewController) -> String? {
        (sut.contentUnavailableConfiguration as? UIContentUnavailableConfiguration)?.text
    }

    @Test("opening the screen loads the feed and shows one cell per photo", .timeLimit(.minutes(1)))
    func showsOneCellPerPhoto() async {
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...3)]))

        await waitUntil { sut.collectionView.numberOfSections == 1 }

        #expect(sut.collectionView.numberOfItems(inSection: 0) == 3)
        #expect(sut.contentUnavailableConfiguration == nil)
    }

    @Test("a feed that cannot load is explained in place of the grid", .timeLimit(.minutes(1)))
    func explainsFailedLoad() async {
        let sut = makeSUT(PhotoServiceStub(error: NetworkError.offline))

        await waitUntil { unavailableText(of: sut) == "You're offline" }

        #expect(sut.collectionView.numberOfSections == 0)
    }

    @Test("bringing one of the last photos on screen asks for the next page", .timeLimit(.minutes(1)))
    func requestsNextPageNearTheEnd() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...30)])
        let sut = makeSUT(service)
        await waitUntil { sut.collectionView.numberOfSections == 1 }

        sut.collectionView(sut.collectionView, willDisplay: PhotoCell(), forItemAt: IndexPath(item: 29, section: 0))

        await service.waitForRequest(page: 2)
        #expect(await service.requestedPages == [1, 2])
    }

    @Test("tapping a photo reports which photo it was", .timeLimit(.minutes(1)))
    func reportsTappedPhoto() async {
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...3)]))
        var selected: [Photo.ID] = []
        sut.onSelectPhoto = { selected.append($0) }
        await waitUntil { sut.collectionView.numberOfSections == 1 }

        sut.collectionView(sut.collectionView, didSelectItemAt: IndexPath(item: 1, section: 0))

        #expect(selected == ["2"])
    }

    @Test("a screen that goes away cancels the loading it started", .timeLimit(.minutes(1)))
    func cancelsLoadingWhenItGoesAway() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...3)])
        await service.holdNextRequest(forPage: 1)
        var sut: GalleryViewController? = makeSUT(service)
        weak var screen = sut
        await service.waitForRequest(page: 1)

        sut = nil
        #expect(screen == nil, "nothing else keeps the screen alive")

        await service.waitForCancelledRequest()
        #expect(await service.cancelledRequestCount == 1)
    }

    @Test(
        "photos are laid out as rows of equal squares, as many per row as the width allows",
        .timeLimit(.minutes(1)),
        arguments: [(402.0, 3), (750.0, 5), (820.0, 6)]
    )
    func laysOutSquareRows(width: Double, columns: Int) async throws {
        let sut = makeSUT(PhotoServiceStub(pages: [1: Photo.samples(1...30)]))
        sut.view.frame = CGRect(x: 0, y: 0, width: width, height: 900)
        await waitUntil { sut.collectionView.numberOfSections == 1 }
        sut.view.layoutIfNeeded()

        let frames = try (0...columns).map { index in
            try #require(sut.collectionView.layoutAttributesForItem(at: IndexPath(item: index, section: 0))).frame
        }

        let firstRow = frames.prefix(columns)
        let side = try #require(firstRow.first).width
        #expect(firstRow.allSatisfy { $0.minY == 0 && $0.width == side && $0.height == side })
        #expect(abs(side * CGFloat(columns) + 2 * CGFloat(columns - 1) - width) < 1, "a row fills the width")
        #expect(try #require(firstRow.last).maxX <= width)
        #expect(try #require(frames.last).minY > 0, "the photo after a full row starts the next row")
    }

    @Test(
        "when the next page fails, the end of the list grows to fit the message and its retry button",
        .timeLimit(.minutes(1))
    )
    func footerGrowsWhenNextPageFails() async throws {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...6)])
        let sut = makeSUT(service)
        sut.view.frame = CGRect(x: 0, y: 0, width: 402, height: 800)
        await waitUntil { sut.collectionView.numberOfSections == 1 }
        sut.view.layoutIfNeeded()
        let footerPath = IndexPath(item: 0, section: 0)
        let footerKind = UICollectionView.elementKindSectionFooter
        func footerHeight() throws -> CGFloat {
            try #require(sut.collectionView.layoutAttributesForSupplementaryElement(ofKind: footerKind, at: footerPath))
                .frame.height
        }
        #expect(try footerHeight() == 64)

        await service.fail(with: NetworkError.offline)
        sut.collectionView(sut.collectionView, willDisplay: PhotoCell(), forItemAt: IndexPath(item: 5, section: 0))
        await service.waitForRequest(page: 2)
        await waitUntil {
            sut.view.layoutIfNeeded()
            return (try? footerHeight()) != 64
        }

        // One line of small text, a gap, a small button and the margins come to well over 80 points.
        #expect(try footerHeight() > 80)
    }
}
