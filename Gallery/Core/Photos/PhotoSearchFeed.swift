import Foundation

/// One search, seen as a feed of its own.
///
/// The gallery's view model pages through any `PhotoService`. Handing it this one gives the results
/// of a search everything the main feed has: pages, pull to refresh, the states for loading, nothing
/// and failure, and the detail screen.
struct PhotoSearchFeed: PhotoService {
    let query: String
    let service: any PhotoSearchService

    func fetchPhotos(page: Int) async throws -> [Photo] {
        try await service.searchPhotos(matching: query, page: page)
    }
}
