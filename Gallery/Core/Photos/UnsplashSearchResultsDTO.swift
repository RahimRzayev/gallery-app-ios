import Foundation

/// The answer of the Unsplash "Search Photos" endpoint: the photos sit inside an object, next to
/// the totals. Only the photos are declared; the decoder ignores the rest.
struct UnsplashSearchResultsDTO: Decodable {
    let results: [UnsplashPhotoDTO]
}
