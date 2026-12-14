import UIKit

/// Loads images, looking in memory first, then on disk, and only then on the network.
actor CachedImageLoader: ImageLoader, ImageKeeping {
    private let httpClient: any HTTPClient
    private let diskStore: DiskImageStore
    private let memoryCache: ImageMemoryCache
    /// Loads in progress, so several callers wanting the same image wait for one download.
    private var loadsInProgress: [URL: Load] = [:]
    /// The run of `keepOnly` asked for last. Each run waits for the one before it.
    private var lastKeeping: Task<Void, Never>?
    /// The images to keep, as last asked for.
    private var urlsToKeep: Set<URL> = []

    /// One shared load and the number of callers still waiting for it.
    private struct Load {
        /// Tells this load apart from a later one for the same URL.
        let id: UUID
        let task: Task<UIImage, any Error>
        var waiterCount = 1
    }

    /// - Parameter memoryByteLimit: Upper bound for decoded images kept in memory.
    init(httpClient: any HTTPClient, diskStore: DiskImageStore, memoryByteLimit: Int = 100 * 1024 * 1024) {
        self.httpClient = httpClient
        self.diskStore = diskStore
        memoryCache = ImageMemoryCache(byteLimit: memoryByteLimit)
    }

    nonisolated func cachedImage(for url: URL) -> UIImage? {
        memoryCache.image(for: url)
    }

    func image(for url: URL) async throws -> UIImage {
        if let cached = memoryCache.image(for: url) {
            return cached
        }

        // Joining happens before the first `await`, so no other caller can slip in between
        // "is a load running?" and "register as waiting for it".
        let load = joinLoad(for: url)

        return try await withTaskCancellationHandler {
            let image = try await load.task.value
            // The download may have finished for another caller; this one was still cancelled.
            try Task.checkCancellation()
            return image
        } onCancel: {
            Task { await self.waiterDidCancel(url: url, loadID: load.id) }
        }
    }

    func keepOnly(_ urls: [URL]) async {
        // One run at a time, in the order they were asked for. Two runs side by side could delete
        // a file the other has just decided to keep; in order, the list asked for last is what stays.
        let previous = lastKeeping
        let keeping = Task {
            await previous?.value
            urlsToKeep = Set(urls)
            await diskStore.releaseKept(except: urls)
            for url in urls {
                await keep(url)
            }
        }
        lastKeeping = keeping
        await keeping.value
    }

    /// Keeps the image for `url`, loading it when it is not on disk.
    private func keep(_ url: URL) async {
        if await diskStore.keep(url) {
            return
        }
        // Loaded like an image for a screen. A download that is already running is waited for
        // instead of started a second time, and an error page fails the load, so it is never kept.
        _ = try? await joinLoad(for: url).task.value
        // Moves the file a load has put in the cache. A load that downloaded it has done so already.
        _ = await diskStore.keep(url)
    }

    /// Returns the load in progress for `url` with this caller counted in, or starts one.
    private func joinLoad(for url: URL) -> Load {
        if var running = loadsInProgress[url] {
            running.waiterCount += 1
            loadsInProgress[url] = running
            return running
        }

        let id = UUID()
        let task = Task {
            defer { finishLoad(url: url, loadID: id) }

            let image = try await loadFromDiskOrNetwork(url)
            memoryCache.store(image, for: url)
            return image
        }
        let load = Load(id: id, task: task)
        loadsInProgress[url] = load
        return load
    }

    /// Forgets a finished load, unless a newer load for the same URL has taken its place.
    private func finishLoad(url: URL, loadID: UUID) {
        if loadsInProgress[url]?.id == loadID {
            loadsInProgress[url] = nil
        }
    }

    /// Stops the shared download once nobody is waiting for it any more.
    private func waiterDidCancel(url: URL, loadID: UUID) {
        guard var load = loadsInProgress[url], load.id == loadID else { return }

        load.waiterCount -= 1
        if load.waiterCount > 0 {
            loadsInProgress[url] = load
        } else {
            // Removed straight away, so a new request starts a fresh download instead of joining a cancelled one.
            loadsInProgress[url] = nil
            load.task.cancel()
        }
    }

    private func loadFromDiskOrNetwork(_ url: URL) async throws -> UIImage {
        if let data = await diskStore.data(for: url), let image = await Self.decode(data) {
            return image
        }

        let (data, response) = try await httpClient.translatedData(for: URLRequest(url: url))

        guard (200..<300).contains(response.statusCode) else {
            throw NetworkError.unexpectedStatus(response.statusCode)
        }
        guard let image = await Self.decode(data) else {
            throw NetworkError.decodingFailed
        }
        await diskStore.store(data, for: url)
        // An image to keep that could not be downloaded when it was asked for is kept now.
        if urlsToKeep.contains(url) {
            _ = await diskStore.keep(url)
        }
        return image
    }

    /// Decodes the bytes here, off the main thread. Without this, UIKit decodes lazily on the main
    /// thread the first time the image is drawn, which causes dropped frames while scrolling.
    private static func decode(_ data: Data) async -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        return await image.byPreparingForDisplay() ?? image
    }
}
