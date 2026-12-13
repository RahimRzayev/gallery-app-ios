import Foundation

/// Everything that can go wrong while talking to the API, in terms the rest of the app can act on.
enum NetworkError: Error, Equatable, Sendable {
    /// The device has no usable internet connection.
    case offline
    /// The request did not complete for another connection reason, such as a timeout.
    case transport(URLError.Code)
    /// The access key is missing, wrong or revoked (HTTP 401).
    case unauthorized
    /// The hourly request quota is used up (HTTP 403 with no requests remaining).
    case rateLimited
    /// The server answered with a status the app has no specific handling for.
    case unexpectedStatus(Int)
    /// The response arrived but did not have the expected shape.
    case decodingFailed
}

extension NetworkError {
    /// Translates whatever an `HTTPClient` threw into an error the app can act on, so callers
    /// only ever see `NetworkError` or cancellation.
    /// Cancellation stays cancellation, so callers can ignore it instead of showing an error.
    static func translating(_ error: any Error) -> any Error {
        switch error {
        case is CancellationError, is NetworkError:
            return error
        case let urlError as URLError:
            switch urlError.code {
            case .cancelled:
                return CancellationError()
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .cannotFindHost, .dnsLookupFailed:
                return NetworkError.offline
            default:
                return NetworkError.transport(urlError.code)
            }
        default:
            return NetworkError.transport(.unknown)
        }
    }
}
