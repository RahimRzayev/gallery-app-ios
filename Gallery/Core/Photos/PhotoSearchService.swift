import Foundation

/// Finds photos by the words a person typed.
protocol PhotoSearchService: Sendable {
    /// Loads one page of the photos that match `query`. A query that matches nothing is an empty page.
    /// - Parameter page: Page number, starting at 1.
    func searchPhotos(matching query: String, page: Int) async throws -> [Photo]
}
