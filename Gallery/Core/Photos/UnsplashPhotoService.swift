import Foundation

/// Loads the photo feed from the Unsplash "List Photos" endpoint.
struct UnsplashPhotoService: PhotoService {
    /// Photos per request, as the brief requires.
    static let pageSize = 30

    private let httpClient: any HTTPClient
    private let accessKey: String

    init(httpClient: any HTTPClient, accessKey: String) {
        self.httpClient = httpClient
        self.accessKey = accessKey
    }

    func fetchPhotos(page: Int) async throws -> [Photo] {
        let (data, response) = try await httpClient.data(for: makePhotosRequest(page: page))
        try validate(response)

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode([UnsplashPhotoDTO].self, from: data).map { $0.toPhoto() }
    }

    private func validate(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200..<300:
            return
        case 401:
            throw NetworkError.unauthorized
        case 403 where response.value(forHTTPHeaderField: "X-Ratelimit-Remaining") == "0":
            throw NetworkError.rateLimited
        default:
            throw NetworkError.unexpectedStatus(response.statusCode)
        }
    }

    private func makePhotosRequest(page: Int) throws -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.unsplash.com"
        components.path = "/photos"
        components.queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(Self.pageSize))
        ]

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Client-ID \(accessKey)", forHTTPHeaderField: "Authorization")
        request.setValue("v1", forHTTPHeaderField: "Accept-Version")
        return request
    }
}
