import Foundation
@testable import Gallery
import Testing

@Suite("UnsplashPhotoService")
struct UnsplashPhotoServiceTests {
    @Test("fetchPhotos returns the photos the API sent, in the same order")
    func fetchPhotosReturnsPhotos() async throws {
        let sut = UnsplashPhotoService(
            httpClient: HTTPClientStub(body: PhotoFixtures.twoPhotosJSON),
            accessKey: "test-key"
        )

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
            first.imageURLs.regular.absoluteString
                == "https://images.unsplash.com/photo-1791395026796-6f2306503e0e?w=1080"
        )
    }

    @Test("a photo without a description has none, instead of failing the whole page")
    func fetchPhotosKeepsMissingDescriptionEmpty() async throws {
        let sut = UnsplashPhotoService(
            httpClient: HTTPClientStub(body: PhotoFixtures.twoPhotosJSON),
            accessKey: "test-key"
        )

        let photos = try await sut.fetchPhotos(page: 1)

        #expect(photos.last?.description == nil)
        #expect(photos.last?.title == "Woman in sunglasses and fur coat")
    }

    @Test("fetchPhotos asks the List Photos endpoint for the requested page, 30 photos at a time")
    func fetchPhotosRequestsThePage() async throws {
        let client = HTTPClientStub(body: PhotoFixtures.twoPhotosJSON)
        let sut = UnsplashPhotoService(httpClient: client, accessKey: "test-key")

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
        let sut = UnsplashPhotoService(httpClient: client, accessKey: "test-key")

        _ = try await sut.fetchPhotos(page: 1)

        let request = try #require(await client.requests.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Client-ID test-key")
        #expect(request.value(forHTTPHeaderField: "Accept-Version") == "v1")
    }
}
