import Foundation

/// Finds photos by the words a person typed.
protocol PhotoSearchService: Sendable {
    /// Loads one page of the photos that match `query`. A query that matches nothing is an empty page.
    /// - Parameter page: Page number, starting at 1.
    func searchPhotos(matching query: String, page: Int) async throws -> PhotoSearchPage
}

/// One page of what a search found, and how many pages there are.
struct PhotoSearchPage: Equatable, Sendable {
    let photos: [Photo]
    /// The number of pages the search has in all. 0 when nothing was found.
    let pageCount: Int
}
