import Foundation

/// The one thing the app needs from a network stack: send a request, get bytes and an HTTP response back.
///
/// Services depend on this protocol rather than on `URLSession`, so tests can answer requests without a network.
protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}
