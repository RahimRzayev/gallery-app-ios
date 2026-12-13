import Combine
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

    @Test(
        "when two loads of the first page overlap, the one started last decides what is shown",
        .timeLimit(.minutes(1))
    )
    func latestFirstPageLoadWins() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...3)], error: NetworkError.offline)
        let sut = makeSUT(service)
        await service.holdNextRequest(forPage: 1)
        let failingLoad = Task { await sut.loadFirstPage() }
        await service.waitForRequest(page: 1)
        await service.fail(with: nil)

        await sut.refresh()
        await service.release(page: 1)
        await failingLoad.value

        #expect(sut.state.content == .photos(Photo.samples(1...3)))
    }

    @Test(
        "a load of the first page that was overtaken shows nothing, even when it finishes first",
        .timeLimit(.minutes(1))
    )
    func overtakenFirstPageLoadShowsNothing() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...3)])
        let sut = makeSUT(service)
        await service.holdNextRequest(forPage: 1)
        let olderLoad = Task { await sut.loadFirstPage() }
        await service.waitForRequest(page: 1)
        await service.setPage(1, to: Photo.samples(101...103))
        await service.holdNextRequest(forPage: 1)
        let newerLoad = Task { await sut.refresh() }
        await service.waitForRequest(page: 1, count: 2)

        await service.releaseOldestRequest(forPage: 1)
        await olderLoad.value
        #expect(sut.state.content == .loading)

        await service.release(page: 1)
        await newerLoad.value
        #expect(sut.state.content == .photos(Photo.samples(101...103)))
    }

    @Test("a cancelled load of the first page puts back what was shown before it")
    func cancelledFirstLoadPutsBackWhatWasShown() async {
        let service = PhotoServiceStub(error: NetworkError.offline)
        let sut = makeSUT(service)
        await sut.loadFirstPage()
        await service.fail(with: CancellationError())

        await sut.loadFirstPage()

        #expect(sut.state.content == .failed(ErrorMessage(error: NetworkError.offline)))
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
        await service.holdNextRequest(forPage: 2)
        let firstRequest = Task { await sut.loadNextPageIfNeeded(displayedIndex: 29) }
        await service.waitForRequest(page: 2)

        #expect(sut.state.nextPage == .loading)
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        await service.release(page: 2)
        await firstRequest.value

        #expect(sut.state.content == .photos(Photo.samples(1...60)))
        #expect(await service.requestedPages == [1, 2])
    }

    @Test("a page that only repeats photos already shown is skipped, and the page after it is loaded instead")
    func skipsPageOfRepeats() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(1...30))
        await service.setPage(3, to: Photo.samples(31...60))

        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        #expect(sut.state == GalleryViewState(content: .photos(Photo.samples(1...60)), nextPage: .idle))
        #expect(await service.requestedPages == [1, 2, 3])
    }

    @Test("a next page whose loading was cancelled is not reported as a failure, and can be asked for again")
    func cancelledNextPageIsNotAFailure() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await service.fail(with: CancellationError())
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        #expect(sut.state == GalleryViewState(content: .photos(Photo.samples(1...30)), nextPage: .idle))

        await service.fail(with: nil)
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        #expect(sut.state.content == .photos(Photo.samples(1...60)))
    }

    @Test("a loaded page reaches the screen as one change, never as photos with a spinner still under them")
    func publishesEachPageOnce() async {
        let (sut, _) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        var published: [GalleryViewState] = []
        let subscription = sut.$state.dropFirst().sink { published.append($0) }

        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        #expect(published == [
            GalleryViewState(content: .photos(Photo.samples(1...30)), nextPage: .loading),
            GalleryViewState(content: .photos(Photo.samples(1...60)), nextPage: .idle)
        ])
        subscription.cancel()
    }

    @Test("a next page that fails keeps the photos already shown and says why")
    func keepsPhotosWhenNextPageFails() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await service.fail(with: NetworkError.rateLimited)

        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        #expect(sut.state.content == .photos(Photo.samples(1...30)))
        #expect(sut.state.nextPage == .failed(ErrorMessage(error: NetworkError.rateLimited)))
    }

    @Test("after a next page fails, scrolling does not ask for it again; only retrying does")
    func retriesFailedNextPageOnlyOnRequest() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await service.fail(with: NetworkError.offline)
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        await service.fail(with: nil)

        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        #expect(await service.requestedPages == [1, 2])

        await sut.retryNextPage()
        #expect(sut.state.content == .photos(Photo.samples(1...60)))
        #expect(sut.state.nextPage == .idle)
        #expect(await service.requestedPages == [1, 2, 2])
    }

    @Test("retrying does nothing unless a next page has failed")
    func retryNeedsAFailedPage() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))

        await sut.retryNextPage()

        #expect(await service.requestedPages == [1])
    }

    @Test("an empty page means the feed has ended, and nothing more is requested")
    func stopsAtTheEndOfTheFeed() async {
        let (sut, service) = await makeLoadedSUT(secondPage: [])

        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        #expect(sut.state.content == .photos(Photo.samples(1...30)))
        #expect(sut.state.nextPage == .finished)
        #expect(await service.requestedPages == [1, 2])
    }

    // MARK: - Refresh

    @Test("refreshing replaces the list with the current first page and pages on from there")
    func refreshReplacesTheList() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        await service.setPage(1, to: Photo.samples(101...130))

        await sut.refresh()
        #expect(sut.state.content == .photos(Photo.samples(101...130)))

        // Photos 31 to 60 were in the old list. In the new one they are new again.
        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        #expect(sut.state.content == .photos(Photo.samples(101...130) + Photo.samples(31...60)))
        #expect(await service.requestedPages == [1, 2, 1, 2])
    }

    @Test("refreshing lets a list that had reached its end page again")
    func refreshReopensTheEndOfTheList() async {
        let (sut, _) = await makeLoadedSUT(secondPage: [])
        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        await sut.refresh()

        #expect(sut.state.nextPage == .idle)
    }

    @Test("a failed refresh keeps the photos on screen and reports the failure once")
    func failedRefreshKeepsPhotos() async {
        let (sut, service) = await makeLoadedSUT(secondPage: [])
        var reported: [ErrorMessage] = []
        let subscription = sut.refreshFailures.sink { reported.append($0) }
        await service.fail(with: NetworkError.offline)

        await sut.refresh()

        #expect(sut.state.content == .photos(Photo.samples(1...30)))
        #expect(reported == [ErrorMessage(error: NetworkError.offline)])
        subscription.cancel()
    }

    @Test("refreshing a gallery that failed to load shows the photos, or the newest reason it cannot")
    func refreshWithoutPhotosUpdatesTheScreen() async {
        let service = PhotoServiceStub(pages: [1: Photo.samples(1...3)], error: NetworkError.offline)
        let sut = makeSUT(service)
        var reported: [ErrorMessage] = []
        let subscription = sut.refreshFailures.sink { reported.append($0) }
        await sut.loadFirstPage()

        await service.fail(with: NetworkError.rateLimited)
        await sut.refresh()
        #expect(sut.state.content == .failed(ErrorMessage(error: NetworkError.rateLimited)))
        #expect(reported.isEmpty)

        await service.fail(with: nil)
        await sut.refresh()
        #expect(sut.state.content == .photos(Photo.samples(1...3)))
        subscription.cancel()
    }

    @Test("a cancelled refresh changes nothing and reports nothing")
    func cancelledRefreshIsSilent() async {
        let (sut, service) = await makeLoadedSUT(secondPage: [])
        var reported: [ErrorMessage] = []
        let subscription = sut.refreshFailures.sink { reported.append($0) }
        await service.fail(with: CancellationError())

        await sut.refresh()

        #expect(sut.state.content == .photos(Photo.samples(1...30)))
        #expect(reported.isEmpty)
        subscription.cancel()
    }

    @Test(
        "a next page that arrives after a refresh belongs to the old list and is dropped",
        .timeLimit(.minutes(1))
    )
    func dropsNextPageOfReplacedList() async {
        let (sut, service) = await makeLoadedSUT(secondPage: Photo.samples(31...60))
        await service.holdNextRequest(forPage: 2)
        let oldNextPage = Task { await sut.loadNextPageIfNeeded(displayedIndex: 29) }
        await service.waitForRequest(page: 2)
        await service.setPage(1, to: Photo.samples(101...130))
        await service.setPage(2, to: Photo.samples(131...160))

        await sut.refresh()
        await service.release(page: 2)
        await oldNextPage.value
        #expect(sut.state == GalleryViewState(content: .photos(Photo.samples(101...130)), nextPage: .idle))

        await sut.loadNextPageIfNeeded(displayedIndex: 29)
        #expect(sut.state.content == .photos(Photo.samples(101...160)))
        #expect(await service.requestedPages == [1, 2, 1, 2])
    }
}
