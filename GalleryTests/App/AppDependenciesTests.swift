import Foundation
@testable import Gallery
import Testing

@Suite("AppDependencies")
struct AppDependenciesTests {
    @Test("without an access key the feed and the search report that the key is needed, and nothing is sent")
    func missingKeyFailsWithoutARequest() async {
        let client = HTTPClientStub()
        let sut = AppDependencies.makePhotoService(accessKey: nil, httpClient: client)

        await #expect(throws: NetworkError.unauthorized) {
            try await sut.fetchPhotos(page: 1)
        }
        await #expect(throws: NetworkError.unauthorized) {
            try await sut.searchPhotos(matching: "forest", page: 1)
        }
        #expect(await client.requests.isEmpty)
    }

    @Test("with an access key the feed is requested from Unsplash using that key")
    func keyIsSentWithFeedRequests() async throws {
        let client = HTTPClientStub(body: PhotoFixtures.twoPhotosJSON)
        let sut = AppDependencies.makePhotoService(accessKey: "test-key", httpClient: client)

        _ = try await sut.fetchPhotos(page: 1)

        let request = try #require(await client.requests.first)
        #expect(request.url?.host() == "api.unsplash.com")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Client-ID test-key")
    }
}
