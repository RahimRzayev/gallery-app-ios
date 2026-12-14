import Foundation

/// A failure put into words a person can act on.
struct ErrorMessage: Equatable, Sendable {
    let title: String
    let detail: String
    /// SF Symbol shown next to the message.
    let symbolName: String
}

extension ErrorMessage {
    init(error: any Error) {
        guard let networkError = error as? NetworkError else {
            self = .general
            return
        }

        switch networkError {
        case .offline:
            self.init(
                title: String(localized: "You're offline"),
                detail: String(localized: "Check your connection and try again."),
                symbolName: "wifi.slash"
            )
        case .transport:
            self.init(
                title: String(localized: "Couldn't reach Unsplash"),
                detail: String(localized: "The connection failed. Try again in a moment."),
                symbolName: "icloud.slash"
            )
        case .unauthorized:
            self.init(
                title: String(localized: "Check your Unsplash access key"),
                detail: String(
                    localized: """
                    The key is missing or Unsplash rejected it. \
                    Put a valid key in Config/Secrets.xcconfig, then build and run again.
                    """
                ),
                symbolName: "key"
            )
        case .rateLimited:
            self.init(
                title: String(localized: "Hourly limit reached"),
                detail: String(localized: "Unsplash allows 50 requests per hour with a demo key. Try again later."),
                symbolName: "hourglass"
            )
        case .unexpectedStatus(let statusCode):
            self.init(
                title: String(localized: "Unsplash is having trouble"),
                detail: String(localized: "The server answered with error \(statusCode). Try again in a moment."),
                symbolName: "exclamationmark.triangle"
            )
        case .decodingFailed:
            self.init(
                title: String(localized: "Unexpected response"),
                detail: String(localized: "Unsplash sent something the app couldn't read. Try again later."),
                symbolName: "exclamationmark.triangle"
            )
        }
    }

    /// A photo could not be added to the favourites or removed from them.
    static let favouriteNotSaved = ErrorMessage(
        title: String(localized: "Couldn't update favourites"),
        detail: String(localized: "The change was not saved. Try again in a moment."),
        symbolName: "heart.slash"
    )

    static let collectionNotSaved = ErrorMessage(
        title: String(localized: "Couldn't update collections"),
        detail: String(localized: "The change was not saved. Try again in a moment."),
        symbolName: "rectangle.stack.badge.minus"
    )

    /// The database of the favourites could not be opened or read.
    static let favouritesUnavailable = ErrorMessage(
        title: String(localized: "Favourites are unavailable"),
        detail: String(localized: "The app couldn't open its storage. Close the app and open it again."),
        symbolName: "heart.slash"
    )

    private static let general = ErrorMessage(
        title: String(localized: "Something went wrong"),
        detail: String(localized: "Try again in a moment."),
        symbolName: "exclamationmark.triangle"
    )
}
