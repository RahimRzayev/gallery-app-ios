import Foundation

/// One search, seen as a feed of its own.
///
/// The gallery's view model pages through any `PhotoService`. Handing it this one gives the results
/// of a search everything the main feed has: pages, pull to refresh, the states for loading, nothing
/// and failure, and the detail screen.
actor PhotoSearchFeed: PhotoService {
    private let query: String
    private let service: any PhotoSearchService
    /// How many pages the search has, once an answer has said so.
    private var pageCount: Int?

    init(query: String, service: any PhotoSearchService) {
        self.query = query
        self.service = service
    }

    func fetchPhotos(page: Int) async throws -> [Photo] {
        // The view model learns that a list has ended from an empty page. A search says how many
        // pages it has, so the page after the last one is answered here and costs no request.
        // The first page is always asked for: that is what a refresh does.
        if let pageCount, page > 1, page > pageCount {
            return []
        }

        let answer = try await service.searchPhotos(matching: query, page: page)
        pageCount = answer.pageCount
        return answer.photos
    }
}
