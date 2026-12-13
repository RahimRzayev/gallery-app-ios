import Foundation

/// Loads the photo feed from the Unsplash "List Photos" endpoint.
struct UnsplashPhotoService: PhotoService {
    private let httpClient: any HTTPClient
    private let accessKey: String

    init(httpClient: any HTTPClient, accessKey: String) {
        self.httpClient = httpClient
        self.accessKey = accessKey
    }

    func fetchPhotos(page: Int) async throws -> [Photo] {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.unsplash.com"
        components.path = "/photos"

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        let (data, _) = try await httpClient.data(for: URLRequest(url: url))

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode([UnsplashPhotoDTO].self, from: data).map { $0.toPhoto() }
    }
}
