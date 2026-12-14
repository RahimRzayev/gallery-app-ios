@testable import Gallery
import Testing
import UIKit

/// Checks that the pager is wired to its view model: which page it opens on, which pages it offers
/// next to one, and that it reports the photo on screen.
@MainActor
@Suite("PhotoPagerViewController")
struct PhotoPagerViewControllerTests {
    private let source = PhotoListSourceStub(photos: Photo.samples(1...3))
    private let pageController = PageViewControllerSpy(transitionStyle: .scroll, navigationOrientation: .horizontal)

    private func makeSUT(
        startID: Photo.ID,
        onDisplayPhoto: ((Int) -> Void)? = nil
    ) -> PhotoPagerViewController {
        let viewModel = PhotoPagerViewModel(source: source, startID: startID)
        viewModel.onDisplayPhoto = onDisplayPhoto
        let store = FavouritesStore(repository: InMemoryFavouritesRepository())
        let sut = PhotoPagerViewController(viewModel: viewModel, pageViewController: pageController) { photo in
            PhotoDetailViewController(
                viewModel: PhotoDetailViewModel(photo: photo, favouritesStore: store),
                imageLoader: ImageLoaderStub()
            )
        }
        sut.loadViewIfNeeded()
        return sut
    }

    private func page(after page: UIViewController?, in sut: PhotoPagerViewController) -> PhotoDetailViewController? {
        page.flatMap { sut.pageViewController(pageController, viewControllerAfter: $0) } as? PhotoDetailViewController
    }

    private func page(before page: UIViewController?, in sut: PhotoPagerViewController) -> PhotoDetailViewController? {
        page.flatMap { sut.pageViewController(pageController, viewControllerBefore: $0) } as? PhotoDetailViewController
    }

    @Test("the pager opens on the photo that was tapped and reports it as shown")
    func opensOnTheTappedPhoto() {
        var displayedIndexes: [Int] = []

        let sut = makeSUT(startID: "2") { displayedIndexes.append($0) }

        #expect(sut.currentPage?.photo == Photo.sample(id: "2"))
        #expect(displayedIndexes == [1])
    }

    @Test("the pages next to a page show the photos next to its photo")
    func offersNeighbouringPages() {
        let sut = makeSUT(startID: "2")

        #expect(page(before: sut.currentPage, in: sut)?.photo == Photo.sample(id: "1"))
        #expect(page(after: sut.currentPage, in: sut)?.photo == Photo.sample(id: "3"))
    }

    @Test("there is no page before the first photo or after the last one")
    func stopsAtTheEnds() {
        // One after the other: both screens drive the same page controller.
        let first = makeSUT(startID: "1")
        #expect(page(before: first.currentPage, in: first) == nil)

        let last = makeSUT(startID: "3")
        #expect(page(after: last.currentPage, in: last) == nil)
    }

    @Test("when the list grows, the page controller gets its page again and so asks for the neighbours anew")
    func asksAgainWhenTheListGrows() {
        let sut = makeSUT(startID: "3")
        #expect(pageController.shownPages.count == 1)

        source.photos = Photo.samples(1...6)

        #expect(pageController.shownPages.count == 2)
        #expect(pageController.shownPages.last?.first === sut.currentPage, "the photo on screen stays")
        #expect(page(after: sut.currentPage, in: sut)?.photo == Photo.sample(id: "4"))
    }

    @Test("a list that grows during a swipe waits for the swipe to come to rest")
    func waitsForARunningSwipe() {
        let sut = makeSUT(startID: "3")
        sut.pageViewController(pageController, willTransitionTo: [])

        source.photos = Photo.samples(1...6)
        #expect(pageController.shownPages.count == 1, "nothing is replaced under a moving finger")

        sut.pageViewController(
            pageController,
            didFinishAnimating: true,
            previousViewControllers: [],
            transitionCompleted: false
        )
        #expect(pageController.shownPages.count == 2)
    }

    /// The page for the first photo, zoomed in, as the page a swipe is leaving.
    private func makeZoomedPage(leftBehindBy sut: PhotoPagerViewController) throws -> PhotoDetailViewController {
        let page = try #require(page(before: sut.currentPage, in: sut))
        page.loadViewIfNeeded()
        page.imageView.image = UIImage()
        page.view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        page.view.layoutIfNeeded()
        page.zoomView.toggleZoom(at: CGPoint(x: 100, y: 80), animated: false)
        return page
    }

    @Test("a zoomed page that was swiped away shows the whole picture when swiped back to")
    func swipedAwayPageShowsTheWholePicture() throws {
        let sut = makeSUT(startID: "2")
        let left = try makeZoomedPage(leftBehindBy: sut)
        try #require(left.zoomView.isZoomedIn)

        sut.pageViewController(pageController, willTransitionTo: [])
        sut.pageViewController(
            pageController,
            didFinishAnimating: true,
            previousViewControllers: [left],
            transitionCompleted: true
        )

        #expect(left.zoomView.isZoomedIn == false)
    }

    @Test("a swipe that was given up leaves the zoom as it was")
    func abandonedSwipeKeepsTheZoom() throws {
        let sut = makeSUT(startID: "2")
        let left = try makeZoomedPage(leftBehindBy: sut)

        sut.pageViewController(pageController, willTransitionTo: [])
        sut.pageViewController(
            pageController,
            didFinishAnimating: true,
            previousViewControllers: [left],
            transitionCompleted: false
        )

        #expect(left.zoomView.isZoomedIn)
    }

    @Test("a swipe whose end was never reported does not block later photos for good")
    func recoversFromAMissedCallback() {
        let sut = makeSUT(startID: "3")
        sut.pageViewController(pageController, willTransitionTo: [])
        sut.pageViewController(pageController, willTransitionTo: [])
        sut.pageViewController(
            pageController,
            didFinishAnimating: true,
            previousViewControllers: [],
            transitionCompleted: true
        )

        source.photos = Photo.samples(1...6)

        #expect(pageController.shownPages.count == 2)
    }

    @Test("the navigation bar follows the scrolling of the page on screen")
    func barFollowsThePage() throws {
        let sut = makeSUT(startID: "2")

        let page = try #require(sut.currentPage)

        #expect(sut.contentScrollView(for: .top) === page.scrollView)
    }

    @Test("the pager hides the tab bar and keeps its title small")
    func takesTheWholeScreen() {
        let sut = makeSUT(startID: "1")

        #expect(sut.hidesBottomBarWhenPushed)
        #expect(sut.navigationItem.largeTitleDisplayMode == .never)
    }
}
