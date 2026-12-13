import Foundation

/// Everything that can go wrong while talking to the API, in terms the rest of the app can act on.
enum NetworkError: Error, Equatable, Sendable {
    /// The access key is missing, wrong or revoked (HTTP 401).
    case unauthorized
    /// The hourly request quota is used up (HTTP 403 with no requests remaining).
    case rateLimited
    /// The server answered with a status the app has no specific handling for.
    case unexpectedStatus(Int)
}
