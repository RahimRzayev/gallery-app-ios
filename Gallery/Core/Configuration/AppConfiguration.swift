import Foundation

/// Values the app needs that are set at build time (see `Config/Secrets.example.xcconfig`).
struct AppConfiguration: Equatable, Sendable {
    let unsplashAccessKey: String

    enum ConfigurationError: Error, Equatable {
        /// The named Info.plist value is absent, empty, or not text.
        case missingValue(key: String)
    }

    /// - Parameter infoDictionary: The contents of the app's Info.plist.
    init(infoDictionary: [String: Any]) throws {
        let key = "UnsplashAccessKey"
        let value = (infoDictionary[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard !value.isEmpty else {
            throw ConfigurationError.missingValue(key: key)
        }
        unsplashAccessKey = value
    }

    /// Reads the configuration built into the given bundle.
    static func load(from bundle: Bundle = .main) throws -> AppConfiguration {
        try AppConfiguration(infoDictionary: bundle.infoDictionary ?? [:])
    }
}
