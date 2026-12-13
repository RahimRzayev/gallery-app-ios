import Foundation
@testable import Gallery
import Testing
import UIKit

@Suite("CachedImageLoader")
final class CachedImageLoaderTests {
    /// A private folder per test, so disk state never leaks between tests running in parallel.
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "image-loader-tests-\(UUID().uuidString)")
    private let url: URL

    init() throws {
        url = try #require(URL(string: "https://images.example.com/photo-1?w=200"))
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func makeSUT(_ client: HTTPClientStub) -> CachedImageLoader {
        CachedImageLoader(httpClient: client, diskStore: DiskImageStore(directory: directory))
    }

    @Test("returns the image the server sent")
    func loadsImage() async throws {
        let sut = makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6)))

        let image = try await sut.image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
    }
}
