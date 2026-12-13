import Foundation
@testable import Gallery

/// Stands in for the network: answers every request with a canned response and remembers what it was asked.
actor HTTPClientStub: HTTPClient {
    private(set) var requests: [URLRequest] = []

    private var statusCode: Int
    private let headers: [String: String]
    private var body: Data
    private var error: (any Error)?
    private let delay: Duration?

    init(
        statusCode: Int = 200,
        headers: [String: String] = [:],
        body: Data = Data(),
        error: (any Error)? = nil,
        delay: Duration? = nil
    ) {
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
        self.error = error
        self.delay = delay
    }

    /// Changes the canned answer, for tests where the network recovers or breaks part-way through.
    func respond(statusCode: Int = 200, body: Data = Data(), error: (any Error)? = nil) {
        self.statusCode = statusCode
        self.body = body
        self.error = error
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)

        if let delay {
            try await Task.sleep(for: delay)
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
