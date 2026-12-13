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
}
