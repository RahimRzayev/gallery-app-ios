import Foundation
@testable import Gallery
import Testing

@Suite("PhotoSearchFeed")
struct PhotoSearchFeedTests {
    @Test("a page of the feed is that page of the search for its words")
    func asksForThePageOfItsSearch() async throws {
        let service = PhotoServiceStub(searchResults: ["forest": [2: Photo.samples(1...2)]])
        let sut = PhotoSearchFeed(query: "forest", service: service)

        let photos = try await sut.fetchPhotos(page: 2)

        #expect(photos == Photo.samples(1...2))
        #expect(await service.searches == [PhotoServiceStub.Search(query: "forest", page: 2)])
        #expect(await service.requestedPages.isEmpty, "the main feed is not asked")
    }

    @Test("a search that fails fails the page with the same error")
    func passesFailuresOn() async {
        let sut = PhotoSearchFeed(query: "forest", service: PhotoServiceStub(error: NetworkError.rateLimited))

        await #expect(throws: NetworkError.rateLimited) {
            try await sut.fetchPhotos(page: 1)
        }
    }
}
