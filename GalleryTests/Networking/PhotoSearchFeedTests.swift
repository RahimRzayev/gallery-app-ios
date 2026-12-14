import Foundation
@testable import Gallery
import Testing

@Suite("PhotoSearchFeed")
struct PhotoSearchFeedTests {
    private let service = PhotoServiceStub(
        searchResults: ["forest": [1: Photo.samples(1...2), 2: Photo.samples(3...4)]]
    )

    private func search(_ query: String, _ page: Int) -> PhotoServiceStub.Search {
        PhotoServiceStub.Search(query: query, page: page)
    }

    @Test("a page of the feed is that page of the search for its words")
    func asksForThePageOfItsSearch() async throws {
        let sut = PhotoSearchFeed(query: "forest", service: service)

        let photos = try await sut.fetchPhotos(page: 2)

        #expect(photos == Photo.samples(3...4))
        #expect(await service.searches == [search("forest", 2)])
        #expect(await service.requestedPages.isEmpty, "the main feed is not asked")
    }

    @Test("the page after the last one is empty without a request: the search said how many pages it has")
    func endsWithoutAsking() async throws {
        let sut = PhotoSearchFeed(query: "forest", service: service)
        _ = try await sut.fetchPhotos(page: 1)
        _ = try await sut.fetchPhotos(page: 2)

        let pageAfterTheLast = try await sut.fetchPhotos(page: 3)

        #expect(pageAfterTheLast.isEmpty)
        #expect(await service.searches == [search("forest", 1), search("forest", 2)])
    }

    @Test("a search that found nothing is not asked for a second page")
    func asksOnceWhenNothingWasFound() async throws {
        let sut = PhotoSearchFeed(query: "zzqx", service: service)

        #expect(try await sut.fetchPhotos(page: 1).isEmpty)
        #expect(try await sut.fetchPhotos(page: 2).isEmpty)

        #expect(await service.searches == [search("zzqx", 1)])
    }

    @Test("the first page is asked for every time, so a refresh can find what is new")
    func alwaysAsksForTheFirstPage() async throws {
        let sut = PhotoSearchFeed(query: "zzqx", service: service)

        _ = try await sut.fetchPhotos(page: 1)
        _ = try await sut.fetchPhotos(page: 1)

        #expect(await service.searches == [search("zzqx", 1), search("zzqx", 1)])
    }

    @Test("a search that fails fails the page with the same error, and is asked again next time")
    func passesFailuresOn() async throws {
        let sut = PhotoSearchFeed(query: "forest", service: service)
        await service.fail(with: NetworkError.rateLimited)

        await #expect(throws: NetworkError.rateLimited) {
            try await sut.fetchPhotos(page: 2)
        }

        await service.fail(with: nil)
        #expect(try await sut.fetchPhotos(page: 2) == Photo.samples(3...4))
    }
}
