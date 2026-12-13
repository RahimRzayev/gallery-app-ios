import Foundation

/// Source of the photo feed.
protocol PhotoService: Sendable {
    /// Loads one page of the feed.
    /// - Parameter page: Page number, starting at 1.
    func fetchPhotos(page: Int) async throws -> [Photo]
}
