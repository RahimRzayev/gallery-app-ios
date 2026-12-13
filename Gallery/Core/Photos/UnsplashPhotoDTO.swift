import Foundation

/// A photo exactly as the Unsplash API sends it. Only the fields the app uses are declared;
/// the decoder ignores the rest.
struct UnsplashPhotoDTO: Decodable {
    let id: String
    let width: Int
    let height: Int
    let color: String?
    let description: String?
    let altDescription: String?
    let urls: URLs
    let likes: Int
    let user: User

    struct URLs: Decodable {
        let thumb: URL
        let small: URL
        let regular: URL
        let full: URL
    }

    struct User: Decodable {
        let name: String
        let username: String
    }
}

extension UnsplashPhotoDTO {
    /// Converts the API shape into the app's own model, so an API change touches this file only.
    func toPhoto() -> Photo {
        Photo(
            id: id,
            title: altDescription?.nonBlank,
            description: description?.nonBlank,
            size: Photo.PixelSize(width: width, height: height),
            placeholderColorHex: color,
            imageURLs: Photo.ImageURLs(
                thumbnail: urls.thumb,
                small: urls.small,
                regular: urls.regular,
                full: urls.full
            ),
            author: Photo.Author(name: user.name, username: user.username),
            likes: likes
        )
    }
}

private extension String {
    /// The text without surrounding whitespace, or `nil` when nothing is left.
    var nonBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
