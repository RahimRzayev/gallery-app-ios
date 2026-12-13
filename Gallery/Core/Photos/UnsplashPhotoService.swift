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
        } catch {
            throw NetworkError.translating(error)
        }

        try validate(response, body: data)

        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode([UnsplashPhotoDTO].self, from: data).map { $0.toPhoto() }
        } catch {
            throw NetworkError.decodingFailed
        }
    }

    private func validate(_ response: HTTPURLResponse, body: Data) throws {
        switch response.statusCode {
        case 200..<300:
            return
        case 401:
            throw NetworkError.unauthorized
        case 403 where Self.isRateLimitResponse(response, body: body):
            throw NetworkError.rateLimited
        default:
            throw NetworkError.unexpectedStatus(response.statusCode)
        }
    }

    /// Unsplash answers 403 both for an exhausted quota and for a forbidden request.
    /// The quota case is told apart by its header or, failing that, by its plain-text message.
    private static func isRateLimitResponse(_ response: HTTPURLResponse, body: Data) -> Bool {
        if response.value(forHTTPHeaderField: "X-Ratelimit-Remaining") == "0" {
            return true
        }
        return String(bytes: body, encoding: .utf8)?.localizedCaseInsensitiveContains("rate limit exceeded") == true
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
