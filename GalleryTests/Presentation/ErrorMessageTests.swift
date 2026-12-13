import Foundation
@testable import Gallery
import Testing

@Suite("ErrorMessage")
struct ErrorMessageTests {
    @Test("each network failure is explained in its own words", arguments: [
        (NetworkError.offline, "You're offline"),
        (NetworkError.transport(.timedOut), "Couldn't reach Unsplash"),
        (NetworkError.unauthorized, "Unsplash access key needed"),
        (NetworkError.rateLimited, "Hourly limit reached"),
        (NetworkError.unexpectedStatus(503), "Unsplash is having trouble"),
        (NetworkError.decodingFailed, "Unexpected response")
    ])
    func explainsNetworkFailure(error: NetworkError, title: String) {
        #expect(ErrorMessage(error: error).title == title)
    }

    @Test("a rejected key tells the developer where the key goes")
    func unauthorizedPointsAtSecretsFile() {
        #expect(ErrorMessage(error: NetworkError.unauthorized).detail.contains("Config/Secrets.xcconfig"))
    }

    @Test("a server error names its status code")
    func serverErrorNamesStatusCode() {
        #expect(ErrorMessage(error: NetworkError.unexpectedStatus(503)).detail.contains("503"))
    }

    @Test("a failure the app does not recognise still gets a message")
    func unknownFailureGetsGeneralMessage() {
        struct UnknownFailure: Error {}

        #expect(ErrorMessage(error: UnknownFailure()).title == "Something went wrong")
    }
}
