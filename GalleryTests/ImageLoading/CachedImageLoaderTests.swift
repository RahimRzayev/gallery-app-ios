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

    private var cacheDirectory: URL { directory.appending(path: "cache") }

    private func makeSUT(_ client: HTTPClientStub) -> CachedImageLoader {
        CachedImageLoader(
            httpClient: client,
            diskStore: DiskImageStore(directory: cacheDirectory, keptDirectory: directory.appending(path: "kept"))
        )
    }

    /// What the system does when the device runs short of space.
    private func purgeCache() {
        try? FileManager.default.removeItem(at: cacheDirectory)
    }

    private let offline = HTTPClientStub(error: URLError(.notConnectedToInternet))

    @Test("a kept image is still there offline after the system has cleared the cache")
    func keptImageOutlivesThePurge() async throws {
        let firstLaunch = makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6)))
        _ = try await firstLaunch.image(for: url)
        await firstLaunch.keepOnly([url])
        purgeCache()

        let image = try await makeSUT(offline).image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
    }

    @Test("keeping an image that was never loaded downloads it")
    func keepingDownloadsWhatIsMissing() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6))
        await makeSUT(client).keepOnly([url])
        #expect(await client.requests.count == 1)
        purgeCache()

        let image = try await makeSUT(offline).image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
    }

    @Test("keeping an image that is being downloaded waits for that download", .timeLimit(.minutes(1)))
    func keepingJoinsARunningDownload() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6), holdsResponses: true)
        let sut = makeSUT(client)
        let load = Task { [url] in try await sut.image(for: url) }
        await client.waitForRequests(1)

        let keeping = Task { [url] in await sut.keepOnly([url]) }
        await letStartedTasksRun()
        await client.release()
        _ = try await load.value
        await keeping.value

        #expect(await client.requests.count == 1)
        purgeCache()
        #expect(try await makeSUT(offline).image(for: url).size == CGSize(width: 8, height: 6))
    }

    @Test("an image that could not be downloaded for keeping is kept when a screen loads it later")
    func keepsAWantedImageLoadedLater() async throws {
        let client = HTTPClientStub(error: URLError(.notConnectedToInternet))
        let sut = makeSUT(client)
        await sut.keepOnly([url])

        await client.respond(body: TestImage.pngData(width: 8, height: 6))
        _ = try await sut.image(for: url)
        purgeCache()

        #expect(try await makeSUT(offline).image(for: url).size == CGSize(width: 8, height: 6))
    }

    @Test("an image that could not be downloaded for keeping is tried again the next time")
    func keepingTriesAgainLater() async throws {
        await makeSUT(offline).keepOnly([url])

        await makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6))).keepOnly([url])
        purgeCache()

        #expect(try await makeSUT(offline).image(for: url).size == CGSize(width: 8, height: 6))
    }

    @Test("an error page is never kept as if it were the image")
    func doesNotKeepAnErrorBody() async {
        await makeSUT(HTTPClientStub(statusCode: 500, body: TestImage.pngData(width: 8, height: 6))).keepOnly([url])
        await makeSUT(HTTPClientStub(body: Data("not an image".utf8))).keepOnly([url])

        await #expect(throws: NetworkError.offline) {
            try await self.makeSUT(self.offline).image(for: self.url)
        }
    }

    @Test("an image that is no longer to be kept goes when the cache is cleared")
    func releasedImageGoesWithTheCache() async throws {
        let sut = makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6)))
        await sut.keepOnly([url])

        await sut.keepOnly([])
        purgeCache()

        await #expect(throws: NetworkError.offline) {
            try await self.makeSUT(self.offline).image(for: self.url)
        }
    }

    @Test("returns the image the server sent")
    func loadsImage() async throws {
        let sut = makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6)))

        let image = try await sut.image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
    }

    @Test("asking for the same image again does not download it again")
    func doesNotDownloadTheSameImageTwice() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6))
        let sut = makeSUT(client)

        _ = try await sut.image(for: url)
        _ = try await sut.image(for: url)

        #expect(await client.requests.count == 1)
    }

    @Test("a loaded image can be looked up instantly, without waiting")
    func exposesLoadedImageInstantly() async throws {
        let sut = makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6)))
        #expect(sut.cachedImage(for: url) == nil)

        _ = try await sut.image(for: url)

        #expect(sut.cachedImage(for: url)?.size == CGSize(width: 8, height: 6))
    }

    @Test("the instant lookup covers memory only: after a restart it is empty until the image is asked for")
    func instantLookupStartsEmptyAfterRestart() async throws {
        _ = try await makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6))).image(for: url)

        let afterRestart = makeSUT(HTTPClientStub(error: URLError(.notConnectedToInternet)))

        #expect(afterRestart.cachedImage(for: url) == nil)
    }

    @Test("an image downloaded earlier is still available after a restart, without the network")
    func servesImageFromDiskAfterRestart() async throws {
        let firstLaunch = makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6)))
        _ = try await firstLaunch.image(for: url)

        let offlineClient = HTTPClientStub(error: URLError(.notConnectedToInternet))
        let secondLaunch = makeSUT(offlineClient)
        let image = try await secondLaunch.image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
        #expect(await offlineClient.requests.isEmpty)
    }

    @Test("stored images are kept apart by URL")
    func keepsImagesApartByURL() async throws {
        let otherURL = try #require(URL(string: "https://images.example.com/photo-2?w=200"))
        _ = try await makeSUT(HTTPClientStub(body: TestImage.pngData(width: 8, height: 6))).image(for: url)
        _ = try await makeSUT(HTTPClientStub(body: TestImage.pngData(width: 3, height: 5))).image(for: otherURL)

        let afterRestart = makeSUT(HTTPClientStub(error: URLError(.notConnectedToInternet)))

        #expect(try await afterRestart.image(for: url).size == CGSize(width: 8, height: 6))
        #expect(try await afterRestart.image(for: otherURL).size == CGSize(width: 3, height: 5))
    }

    @Test("requests for the same image made while it is downloading share that one download", .timeLimit(.minutes(1)))
    func sharesOneDownloadBetweenSimultaneousRequests() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6), holdsResponses: true)
        let sut = makeSUT(client)
        let url = url // a local copy, so the tasks below do not capture the test object

        let requests = (0..<3).map { _ in Task { try await sut.image(for: url) } }
        await client.waitForRequests(1)
        await letStartedTasksRun()
        await client.release()

        for request in requests {
            #expect(try await request.value.size == CGSize(width: 8, height: 6))
        }
        #expect(await client.requests.count == 1)
    }

    @Test("an error status is reported and its body is never shown as an image")
    func reportsErrorStatus() async {
        let client = HTTPClientStub(statusCode: 404, body: TestImage.pngData(width: 8, height: 6))
        let sut = makeSUT(client)

        await #expect(throws: NetworkError.unexpectedStatus(404)) {
            try await sut.image(for: url)
        }
    }

    @Test("bytes that are not an image are reported as a decoding failure")
    func reportsUndecodableData() async {
        let sut = makeSUT(HTTPClientStub(body: Data("not an image".utf8)))

        await #expect(throws: NetworkError.decodingFailed) {
            try await sut.image(for: url)
        }
    }

    @Test("a connection failure is reported in the app's own terms")
    func reportsConnectionFailure() async {
        let sut = makeSUT(HTTPClientStub(error: URLError(.notConnectedToInternet)))

        await #expect(throws: NetworkError.offline) {
            try await sut.image(for: url)
        }
    }

    @Test("a failed load is not remembered, so trying again can succeed")
    func retriesAfterFailure() async throws {
        let client = HTTPClientStub(error: URLError(.timedOut))
        let sut = makeSUT(client)
        await #expect(throws: NetworkError.transport(.timedOut)) {
            try await sut.image(for: url)
        }

        await client.respond(body: TestImage.pngData(width: 8, height: 6))
        let image = try await sut.image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
    }

    @Test("an error response is not saved to disk as if it were the image")
    func doesNotStoreErrorResponses() async throws {
        let failing = makeSUT(HTTPClientStub(statusCode: 500, body: TestImage.pngData(width: 1, height: 1)))
        _ = try? await failing.image(for: url)

        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6))
        let image = try await makeSUT(client).image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
        #expect(await client.requests.count == 1)
    }

    @Test("cancelling the only request for an image stops its download and stores nothing", .timeLimit(.minutes(1)))
    func stopsDownloadWhenItsOnlyCallerCancels() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6), holdsResponses: true)
        let sut = makeSUT(client)
        let url = url
        let request = Task { try await sut.image(for: url) }
        await client.waitForRequests(1)

        request.cancel()

        await #expect(throws: CancellationError.self) {
            try await request.value
        }
        #expect(await client.cancelledRequestCount == 1)
        let afterRestart = makeSUT(HTTPClientStub(error: URLError(.notConnectedToInternet)))
        await #expect(throws: NetworkError.offline) {
            try await afterRestart.image(for: url)
        }
    }

    @Test(
        "when one of two callers cancels, the other still gets the image from the same download",
        .timeLimit(.minutes(1))
    )
    func keepsDownloadForTheRemainingCaller() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6), holdsResponses: true)
        let sut = makeSUT(client)
        let url = url
        let leaving = Task { try await sut.image(for: url) }
        await client.waitForRequests(1)
        let staying = Task { try await sut.image(for: url) }
        await letStartedTasksRun()

        leaving.cancel()
        await letStartedTasksRun()
        await client.release()

        #expect(try await staying.value.size == CGSize(width: 8, height: 6))
        await #expect(throws: CancellationError.self) {
            try await leaving.value
        }
        #expect(await client.requests.count == 1)
        #expect(await client.cancelledRequestCount == 0)
    }

    @Test("an image can be requested again after its download was cancelled", .timeLimit(.minutes(1)))
    func loadsAgainAfterCancellation() async throws {
        let client = HTTPClientStub(body: TestImage.pngData(width: 8, height: 6), holdsResponses: true)
        let sut = makeSUT(client)
        let url = url
        let cancelled = Task { try await sut.image(for: url) }
        await client.waitForRequests(1)
        cancelled.cancel()
        _ = try? await cancelled.value

        await client.release()
        let image = try await sut.image(for: url)

        #expect(image.size == CGSize(width: 8, height: 6))
        #expect(await client.requests.count == 2)
    }
}
