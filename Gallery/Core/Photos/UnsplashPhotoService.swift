import Foundation

/// Loads the photo feed from the Unsplash "List Photos" endpoint, and searches with "Search Photos".
struct UnsplashPhotoService: PhotoService, PhotoSearchService {
    /// Photos per request, as the brief requires.
    static let pageSize = 30

    private let httpClient: any HTTPClient
    private let accessKey: String

    init(httpClient: any HTTPClient, accessKey: String) {
        self.httpClient = httpClient
        self.accessKey = accessKey
    }

    func fetchPhotos(page: Int) async throws -> [Photo] {
        let photos: [UnsplashPhotoDTO] = try await send(makeRequest(path: "/photos", page: page))
        return photos.map { $0.toPhoto() }
    }

    func searchPhotos(matching query: String, page: Int) async throws -> PhotoSearchPage {
        let request = try makeRequest(
            path: "/search/photos",
            page: page,
            extraQueryItems: [URLQueryItem(name: "query", value: query)]
        )
        let answer: UnsplashSearchResultsDTO = try await send(request)
        return PhotoSearchPage(photos: answer.results.map { $0.toPhoto() }, pageCount: answer.totalPages)
    }

    /// Sends the request and reads the answer as `Answer`. Both endpoints share the checks and the errors.
    private func send<Answer: Decodable>(_ request: URLRequest) async throws -> Answer {
        let (data, response) = try await httpClient.translatedData(for: request)
        try validate(response, body: data)

        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode(Answer.self, from: data)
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

    private func makeRequest(
        path: String,
        page: Int,
        extraQueryItems: [URLQueryItem] = []
    ) throws -> URLRequest {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.unsplash.com"
        components.path = path
        // `URLComponents` escapes spaces, "&" and letters outside ASCII, so those arrive as typed.
        components.queryItems = extraQueryItems + [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(Self.pageSize))
        ]
        // It leaves "+" alone, and a server reads a bare "+" in a query as a space: "c++" would search for "c".
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")

        guard let url = components.url else {
            throw NetworkError.transport(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Client-ID \(accessKey)", forHTTPHeaderField: "Authorization")
        request.setValue("v1", forHTTPHeaderField: "Accept-Version")
        return request
    }
}
