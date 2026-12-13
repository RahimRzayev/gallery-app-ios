import UIKit

/// Loads images, looking in memory first, then on disk, and only then on the network.
actor CachedImageLoader: ImageLoader {
    private let httpClient: any HTTPClient
    private let diskStore: DiskImageStore
    private let memoryCache = NSCache<NSURL, UIImage>()
    /// Loads in progress, so several callers wanting the same image wait for one download.
    private var loadsInProgress: [URL: Task<UIImage, any Error>] = [:]

    init(httpClient: any HTTPClient, diskStore: DiskImageStore) {
        self.httpClient = httpClient
        self.diskStore = diskStore
    }

    func image(for url: URL) async throws -> UIImage {
        if let cached = memoryCache.object(forKey: url as NSURL) {
            return cached
        }

        if let loadInProgress = loadsInProgress[url] {
            return try await loadInProgress.value
        }

        let load = Task { try await loadFromDiskOrNetwork(url) }
        loadsInProgress[url] = load
        defer { loadsInProgress[url] = nil }

        let image = try await load.value
        memoryCache.setObject(image, forKey: url as NSURL)
        return image
    }

    private func loadFromDiskOrNetwork(_ url: URL) async throws -> UIImage {
        if let data = await diskStore.data(for: url), let image = await Self.decode(data) {
            return image
        }

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await httpClient.data(for: URLRequest(url: url))
        } catch {
            throw NetworkError.translating(error)
        }

        guard (200..<300).contains(response.statusCode) else {
            throw NetworkError.unexpectedStatus(response.statusCode)
        }
        guard let image = await Self.decode(data) else {
            throw NetworkError.decodingFailed
        }
        await diskStore.store(data, for: url)
        return image
    }

    /// Decodes the bytes here, off the main thread. Without this, UIKit decodes lazily on the main
    /// thread the first time the image is drawn, which causes dropped frames while scrolling.
    private static func decode(_ data: Data) async -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        return await image.byPreparingForDisplay() ?? image
    }
}
