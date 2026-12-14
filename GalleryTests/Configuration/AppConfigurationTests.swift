@testable import Gallery
import Testing

@Suite("AppConfiguration")
struct AppConfigurationTests {
    @Test("reads the Unsplash access key from the app's Info.plist values")
    func readsAccessKey() throws {
        let sut = try AppConfiguration(infoDictionary: ["UnsplashAccessKey": "abc123"])

        #expect(sut.unsplashAccessKey == "abc123")
    }

    @Test("ignores whitespace around the key")
    func trimsAccessKey() throws {
        let sut = try AppConfiguration(infoDictionary: ["UnsplashAccessKey": "  abc123\n"])

        #expect(sut.unsplashAccessKey == "abc123")
    }

    @Test(
        "a missing, empty or non-text key is reported, naming the key to fix",
        arguments: [
            [:],
            ["UnsplashAccessKey": ""],
            ["UnsplashAccessKey": "   "],
            ["UnsplashAccessKey": 42]
        ] as [[String: any Sendable]]
    )
    func reportsMissingAccessKey(infoDictionary: [String: any Sendable]) {
        #expect(throws: AppConfiguration.ConfigurationError.missingValue(key: "UnsplashAccessKey")) {
            try AppConfiguration(infoDictionary: infoDictionary)
        }
    }
}
