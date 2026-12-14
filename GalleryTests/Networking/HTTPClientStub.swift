import Foundation
@testable import Gallery

/// Stands in for the network: answers every request with a canned response and remembers what it was asked.
///
/// A stub created with `holdsResponses: true` keeps every request waiting until `release()` is called,
/// which lets a test act while a request is in flight without relying on timing.
actor HTTPClientStub: HTTPClient {
    private(set) var requests: [URLRequest] = []
    /// Requests that ended because the task waiting for them was cancelled.
    private(set) var cancelledRequestCount = 0

    private var statusCode: Int
    private let headers: [String: String]
    private var body: Data
    private var error: (any Error)?
    private var isHolding: Bool

    init(
        statusCode: Int = 200,
        headers: [String: String] = [:],
        body: Data = Data(),
        error: (any Error)? = nil,
        holdsResponses: Bool = false
    ) {
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
        self.error = error
        self.isHolding = holdsResponses
    }

    /// Changes the canned answer, for tests where the network recovers or breaks part-way through.
    func respond(statusCode: Int = 200, body: Data = Data(), error: (any Error)? = nil) {
        self.statusCode = statusCode
        self.body = body
        self.error = error
    }

    /// Lets held requests, and all later ones, complete.
    func release() {
        isHolding = false
    }

    /// Returns once at least `count` requests have reached the network.
    func waitForRequests(_ count: Int) async {
        while requests.count < count, !Task.isCancelled {
            await Task.yield()
        }
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)

        while isHolding {
            if Task.isCancelled {
                cancelledRequestCount += 1
                throw URLError(.cancelled) // what URLSession throws for a cancelled request
            }
            await Task.yield()
        }

        if let error {
            throw error
        }

        guard
            let url = request.url,
            let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: headers)
        else {
            throw URLError(.badURL)
        }
        return (body, response)
    }
}
