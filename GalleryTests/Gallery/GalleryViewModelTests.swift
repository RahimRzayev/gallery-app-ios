@testable import Gallery
import Testing

@MainActor
@Suite("GalleryViewModel")
struct GalleryViewModelTests {
    private func makeSUT(_ service: PhotoServiceStub) -> GalleryViewModel {
        GalleryViewModel(photoService: service)
    }

    // MARK: - First page

    @Test("the gallery starts out loading")
    func startsLoading() {
        let sut = makeSUT(PhotoServiceStub())

        #expect(sut.state == GalleryViewState(content: .loading, nextPage: .idle))
    }

    @Test("the first page of the feed is shown once it loads")
    func showsFirstPage() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...3)])
        let sut = makeSUT(service)

        await sut.loadFirstPage()

        #expect(sut.state.content == .photos(Photo.samples(1...3)))
        #expect(await service.requestedPages == [1])
    }

    @Test("a feed without photos is reported as empty")
    func reportsEmptyFeed() async {
        let sut = makeSUT(PhotoServiceStub())

        await sut.loadFirstPage()

        #expect(sut.state.content == .empty)
    }

    @Test("a failed first load says why, and loading again recovers")
    func explainsFailedFirstLoadAndRecovers() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...3)], error: NetworkError.offline)
        let sut = makeSUT(service)

        await sut.loadFirstPage()
        #expect(sut.state.content == .failed(ErrorMessage(error: NetworkError.offline)))

        await service.fail(with: nil)
        await sut.loadFirstPage()
        #expect(sut.state.content == .photos(Photo.samples(1...3)))
    }

    // MARK: - Next pages

    /// A view model that already shows photos 1 to 30, over a feed whose second page is `secondPage`.
    private func makeLoadedSUT(secondPage: [Photo]) async -> (sut: GalleryViewModel, service: PhotoServiceStub) {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...30), 2: secondPage])
        let sut = makeSUT(service)
        await sut.loadFirstPage()
        return (sut, service)
    }

    @Test("showing one of the last ten photos loads the next page and adds it to the list")
    func loadsNextPageNearTheEnd() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))

        await sut.loadNextPageIfNeeded(displayedIndex: 20)

        #expect(sut.state.content == .photos(Photo.samples(1...60)))
        #expect(sut.state.nextPage == .idle)
        #expect(await service.requestedPages == [1, 2])
    }

    @Test("showing a photo further from the end loads nothing")
    func doesNotLoadNextPageEarly() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))

        await sut.loadNextPageIfNeeded(displayedIndex: 19)

        #expect(sut.state.content == .photos(Photo.samples(1...30)))
        #expect(await service.requestedPages == [1])
    }

    @Test("each next page continues where the previous one ended")
    func requestsPagesInOrder() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await service.setPage(3, to: Photo.samples(61...90))

        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        await sut.loadNextPageIfNeeded(displayedIndex: 59)

        #expect(sut.state.content == .photos(Photo.samples(1...90)))
        #expect(await service.requestedPages == [1, 2, 3])
    }

    @Test("a photo the feed repeats on a later page appears once")
    func dropsRepeatedPhotos() async {
        let (sut, _) = await makeLoadedSUT(secondPage: Photo.samples(28...40))

        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        #expect(sut.state.content == .photos(Photo.samples(1...40)))
    }

    @Test(
        "while a page is loading, the end of the list shows it and no second request is made",
        .timeLimit(.minutes(1))
    )
    func loadsOnePageAtATime() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await service.hold(page: 2)
        let firstRequest = Task { await sut.loadNextPageIfNeeded(displayedIndex: 29) }
        await service.waitForRequest(page: 2)

        #expect(sut.state.nextPage == .loading)
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        await service.release(page: 2)
        await firstRequest.value

        #expect(sut.state.content == .photos(Photo.samples(1...60)))
        #expect(await service.requestedPages == [1, 2])
    }
}
