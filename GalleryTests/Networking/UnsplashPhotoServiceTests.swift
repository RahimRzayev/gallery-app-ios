import Foundation
@testable import Gallery
import Testing

@Suite("UnsplashPhotoService")
struct UnsplashPhotoServiceTests {
    private func makeSUT(_ client: HTTPClientStub) -> UnsplashPhotoService {
        UnsplashPhotoService(httpClient: client, accessKey: "test-key")
    }

    @Test("fetchPhotos returns the photos the API sent, in the same order")
    func fetchPhotosReturnsPhotos() async throws {
        let sut = makeSUT(HTTPClientStub(body: PhotoFixtures.twoPhotosJSON))

        let photos = try await sut.fetchPhotos(page: 1)

        #expect(photos.map(\.id) == ["kbv8gQgGHqU", "LSv6FYVaHTg"])

        let first = try #require(photos.first)
        #expect(first.title == "Truck driving on a country road")
        #expect(first.description == "Truck driving on a country road. Texas, USA.")
        #expect(first.author == Photo.Author(name: "Portraits of Modern Dairy", username: "portraitsofmoderndairy"))
        #expect(first.size == Photo.PixelSize(width: 8192, height: 5464))
        #expect(first.placeholderColorHex == "#d9d9d9")
        #expect(first.likes == 2)
        #expect(
            first.imageURLs.thumbnail.absoluteString
                == "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=200"
        )
        #expect(
            first.imageURLs.small.absoluteString
                == "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=400"
        )
        #expect(
            first.imageURLs.regular.absoluteString
                == "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=1080"
        )
        #expect(
            first.imageURLs.full.absoluteString
                == "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?q=85"
        )
    }

    @Test("a photo without a description has none, instead of failing the whole page")
    func fetchPhotosKeepsMissingDescriptionEmpty() async throws {
        let sut = makeSUT(HTTPClientStub(body: PhotoFixtures.twoPhotosJSON))

        let photos = try await sut.fetchPhotos(page: 1)

        #expect(photos.last?.description == nil)
        #expect(photos.last?.title == "Woman in sunglasses and fur coat")
    }

    @Test("blank caption or description text counts as missing, so screens never show an empty line")
    func fetchPhotosTreatsBlankTextAsMissing() async throws {
        let sut = makeSUT(HTTPClientStub(body: PhotoFixtures.photoWithBlankTextJSON))

        let photo = try #require(try await sut.fetchPhotos(page: 1).first)

        #expect(photo.title == nil)
        #expect(photo.description == nil)
    }

    @Test("fetchPhotos asks the List Photos endpoint for the requested page, 30 photos at a time")
    func fetchPhotosRequestsThePage() async throws {
        let client = HTTPClientStub(body: PhotoFixtures.twoPhotosJSON)
        let sut = makeSUT(client)

        _ = try await sut.fetchPhotos(page: 3)

        let request = try #require(await client.requests.first)
        let components = try #require(request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) })
        #expect(components.scheme == "https")
        #expect(components.host == "api.unsplash.com")
        #expect(components.path == "/photos")
        #expect(components.queryItems?.contains(URLQueryItem(name: "page", value: "3")) == true)
        #expect(components.queryItems?.contains(URLQueryItem(name: "per_page", value: "30")) == true)
        #expect(request.httpMethod == "GET")
    }

    @Test("fetchPhotos identifies the app with its access key and pins the API version")
    func fetchPhotosAuthorisesTheRequest() async throws {
        let client = HTTPClientStub(body: PhotoFixtures.twoPhotosJSON)
        let sut = makeSUT(client)

        _ = try await sut.fetchPhotos(page: 1)

        let request = try #require(await client.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Client-ID test-key")
        #expect(request.value(forHTTPHeaderField: "Accept-Version") == "v1")
    }

    @Test(
        "an HTTP failure is reported as the matching error",
        arguments: [
            (401, NetworkError.unauthorized),
            (404, NetworkError.unexpectedStatus(404)),
            (500, NetworkError.unexpectedStatus(500)),
            (503, NetworkError.unexpectedStatus(503))
        ]
    )
    func fetchPhotosReportsHTTPFailure(statusCode: Int, expected: NetworkError) async {
        let sut = makeSUT(HTTPClientStub(statusCode: statusCode))

        await #expect(throws: expected) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("using up the hourly request quota is reported as rate limiting")
    func fetchPhotosReportsRateLimit() async {
        let client = HTTPClientStub(statusCode: 403, headers: ["X-Ratelimit-Remaining": "0"])
        let sut = makeSUT(client)

        await #expect(throws: NetworkError.rateLimited) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("the rate limit response is recognised by its message when the quota header is absent")
    func fetchPhotosReportsRateLimitFromBody() async {
        let client = HTTPClientStub(statusCode: 403, body: Data("Rate Limit Exceeded".utf8))
        let sut = makeSUT(client)

        await #expect(throws: NetworkError.rateLimited) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("a 403 with quota left is not mistaken for rate limiting")
    func fetchPhotosKeepsOtherForbiddenResponsesApart() async {
        let client = HTTPClientStub(statusCode: 403, headers: ["X-Ratelimit-Remaining": "12"])
        let sut = makeSUT(client)

        await #expect(throws: NetworkError.unexpectedStatus(403)) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("a response the app cannot read is reported as a decoding failure")
    func fetchPhotosReportsUnreadableResponse() async {
        let client = HTTPClientStub(body: Data(#"{"errors": ["unexpected shape"]}"#.utf8))
        let sut = makeSUT(client)

        await #expect(throws: NetworkError.decodingFailed) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test(
        "losing the connection is reported as being offline",
        arguments: [
            URLError.Code.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
            .cannotFindHost, .dnsLookupFailed
        ]
    )
    func fetchPhotosReportsOffline(code: URLError.Code) async {
        let sut = makeSUT(HTTPClientStub(error: URLError(code)))

        await #expect(throws: NetworkError.offline) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("any other connection problem keeps its cause")
    func fetchPhotosReportsTransportFailure() async {
        let sut = makeSUT(HTTPClientStub(error: URLError(.timedOut)))

        await #expect(throws: NetworkError.transport(.timedOut)) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("a cancelled request reports cancellation, not a network failure")
    func fetchPhotosReportsCancellation() async {
        let sut = makeSUT(HTTPClientStub(error: URLError(.cancelled)))

        await #expect(throws: CancellationError.self) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("a failure the network layer does not recognise is still reported as a network error")
    func fetchPhotosReportsUnrecognisedFailure() async {
        struct UnrecognisedFailure: Error {}
        let sut = makeSUT(HTTPClientStub(error: UnrecognisedFailure()))

        await #expect(throws: NetworkError.transport(.unknown)) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    @Test("cancelling the surrounding task reports cancellation, not a network failure")
    func fetchPhotosReportsTaskCancellation() async {
        let sut = makeSUT(HTTPClientStub(error: CancellationError()))

        await #expect(throws: CancellationError.self) {
            try await sut.fetchPhotos(page: 1)
        }
    }

    // MARK: - Search

    @Test("searchPhotos returns the photos inside the search answer, in the same order")
    func searchReturnsPhotos() async throws {
        let sut = makeSUT(HTTPClientStub(body: PhotoFixtures.searchResultsJSON))

        let page = try await sut.searchPhotos(matching: "truck", page: 1)

        #expect(page.photos.map(\.id) == ["kbv8gQgGHqU", "LSv6FYVaHTg"])
        #expect(page.photos.first?.title == "Truck driving on a country road")
        #expect(page.photos.first?.author.username == "portraitsofmoderndairy")
        #expect(page.pageCount == 5003)
    }

    @Test("a search that matches nothing is an empty page, not an error")
    func searchReturnsNothing() async throws {
        let sut = makeSUT(HTTPClientStub(body: PhotoFixtures.noSearchResultsJSON))

        let page = try await sut.searchPhotos(matching: "zzqxjvkwpl", page: 1)

        #expect(page == PhotoSearchPage(photos: [], pageCount: 0))
    }

    @Test("searchPhotos asks the Search Photos endpoint for the words and the page, 30 photos at a time")
    func searchRequestsThePage() async throws {
        let client = HTTPClientStub(body: PhotoFixtures.searchResultsJSON)
        let sut = makeSUT(client)

        _ = try await sut.searchPhotos(matching: "red car & café", page: 2)

        let request = try #require(await client.requests.first)
        let components = try #require(request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) })
        #expect(components.host == "api.unsplash.com")
        #expect(components.path == "/search/photos")
        // Read back whole: a space or an ampersand in the words must not cut the query short.
        #expect(components.queryItems?.contains(URLQueryItem(name: "query", value: "red car & café")) == true)
        #expect(components.queryItems?.contains(URLQueryItem(name: "page", value: "2")) == true)
        #expect(components.queryItems?.contains(URLQueryItem(name: "per_page", value: "30")) == true)
        #expect(components.queryItems?.count == 3)
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Client-ID test-key")
        #expect(request.value(forHTTPHeaderField: "Accept-Version") == "v1")
    }

    @Test("a plus sign in the words is sent as a plus sign, not as the space a server would read it as")
    func searchKeepsAPlusSign() async throws {
        let client = HTTPClientStub(body: PhotoFixtures.searchResultsJSON)
        let sut = makeSUT(client)

        _ = try await sut.searchPhotos(matching: "c++ book", page: 1)

        // The address as it goes over the wire: reading it back through `URLComponents` would hide a bare "+".
        let address = try #require(await client.requests.first?.url?.absoluteString)
        #expect(address.contains("query=c%2B%2B%20book&"))
    }

    @Test("a search over the hourly quota is reported as rate limiting, like the feed")
    func searchReportsRateLimit() async {
        let sut = makeSUT(HTTPClientStub(statusCode: 403, headers: ["X-Ratelimit-Remaining": "0"]))

        await #expect(throws: NetworkError.rateLimited) {
            try await sut.searchPhotos(matching: "truck", page: 1)
        }
    }

    @Test("an answer in the feed's shape is not taken for a search answer")
    func searchRefusesTheFeedShape() async {
        let sut = makeSUT(HTTPClientStub(body: PhotoFixtures.twoPhotosJSON))

        await #expect(throws: NetworkError.decodingFailed) {
            try await sut.searchPhotos(matching: "truck", page: 1)
        }
    }
}
