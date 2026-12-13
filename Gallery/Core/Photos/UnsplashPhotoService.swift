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
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await httpClient.data(for: makePhotosRequest(page: page))
        } catch let error as URLError {
            throw Self.appError(for: error)
        }

        try validate(response)

        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode([UnsplashPhotoDTO].self, from: data).map { $0.toPhoto() }
        } catch {
            throw NetworkError.decodingFailed
        }
    }

    /// Translates a `URLSession` failure into an error the app can act on.
    /// Cancellation stays cancellation, so callers can ignore it instead of showing an error.
    private static func appError(for error: URLError) -> any Error {
        switch error.code {
        case .cancelled:
            CancellationError()
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            NetworkError.offline
        default:
            NetworkError.transport(error.code)
        }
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
