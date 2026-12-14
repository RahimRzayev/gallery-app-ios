import Combine
@testable import Gallery
import Testing

@MainActor
@Suite("GalleryViewModel refresh")
struct GalleryViewModelRefreshTests {
    @Test("refreshing replaces the list with the current first page and pages on from there")
    func refreshReplacesTheList() async {
        let (sut, service) = await makeLoadedGalleryViewModel(secondPage: Photo.samples(31...60))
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
        let (sut, _) = await makeLoadedGalleryViewModel(secondPage: [])
        await sut.loadNextPageIfNeeded(displayedIndex: 29)

        await sut.refresh()

        #expect(sut.state.nextPage == .idle)
    }

    @Test("a failed refresh keeps the photos on screen and reports the failure once")
    func failedRefreshKeepsPhotos() async {
        let (sut, service) = await makeLoadedGalleryViewModel(secondPage: [])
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
        let sut = GalleryViewModel(photoService: service, favourites: FavouritesStore.withoutFavourites())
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

    @Test("a cancelled refresh changes nothing and reports nothing", .timeLimit(.minutes(1)))
    func cancelledRefreshIsSilent() async {
        let (sut, service) = await makeLoadedGalleryViewModel(secondPage: [])
        var reported: [ErrorMessage] = []
        let subscription = sut.refreshFailures.sink { reported.append($0) }
        await service.holdNextRequest(forPage: 1)
        let refresh = Task { await sut.refresh() }
        await service.waitForRequest(page: 1, count: 2)

        refresh.cancel()
        await refresh.value

        #expect(sut.state.content == .photos(Photo.samples(1...30)))
        #expect(reported.isEmpty)
        subscription.cancel()
    }

    @Test(
        "a next page that arrives after a refresh belongs to the old list and is dropped",
        .timeLimit(.minutes(1))
    )
    func dropsNextPageOfReplacedList() async {
        let (sut, service) = await makeLoadedGalleryViewModel(secondPage: Photo.samples(31...60))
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
