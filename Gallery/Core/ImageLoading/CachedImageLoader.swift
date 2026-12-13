import UIKit

/// Loads images over the network.
actor CachedImageLoader: ImageLoader {
    private let httpClient: any HTTPClient
    private let diskStore: DiskImageStore

    init(httpClient: any HTTPClient, diskStore: DiskImageStore) {
        self.httpClient = httpClient
        self.diskStore = diskStore
    }

    func image(for url: URL) async throws -> UIImage {
        let (data, _) = try await httpClient.data(for: URLRequest(url: url))

        guard let image = UIImage(data: data) else {
            throw NetworkError.decodingFailed
        }
        return image
    }
}
