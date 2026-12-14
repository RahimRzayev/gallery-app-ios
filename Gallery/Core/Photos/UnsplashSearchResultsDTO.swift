import Foundation

/// The answer of the Unsplash "Search Photos" endpoint: the photos sit inside an object, next to
/// the totals. The number of photos found is not declared; the decoder ignores it.
struct UnsplashSearchResultsDTO: Decodable {
    let totalPages: Int
    let results: [UnsplashPhotoDTO]
}
