import Foundation
@testable import Gallery

/// Stands in for the photo feed and the search: serves canned pages and remembers what was asked for.
///
/// `holdNextRequest(forPage:)` keeps the next request for that page waiting until released,
/// which lets a test act while that request is in flight without relying on timing.
actor PhotoServiceStub: PhotoService, PhotoSearchService {
    struct Search: Equatable {
        let query: String
        let page: Int
    }

    private(set) var requestedPages: [Int] = []
    /// The searches that were asked for, in order. They are not counted in `requestedPages`.
    private(set) var searches: [Search] = []
    /// How many held requests were cancelled by their caller instead of being released.
    private(set) var cancelledRequestCount = 0

    private var pages: [Int: [Photo]]
    private let searchResults: [String: [Int: [Photo]]]
    private var error: (any Error)?
    /// Pages whose next request will be held.
    private var pagesToHold: Set<Int> = []
    /// Requests being held, by the order they arrived in, with the page each one asked for.
    private var heldRequests: [Int: Int] = [:]

    /// - Parameters:
    ///   - pages: Photos by page number. A page that is not listed is empty.
    ///   - searchResults: Photos by search words, then by page number. What is not listed finds nothing.
    init(
        pages: [Int: [Photo]] = [:],
        searchResults: [String: [Int: [Photo]]] = [:],
        error: (any Error)? = nil
    ) {
        self.pages = pages
        self.searchResults = searchResults
        self.error = error
    }

    /// Makes every later request fail with `error`, or succeed again when it is `nil`.
    func fail(with error: (any Error)?) {
        self.error = error
    }

    func setPage(_ page: Int, to photos: [Photo]) {
        pages[page] = photos
    }

    /// Holds the next request for `page`. Requests after that one go straight through.
    func holdNextRequest(forPage page: Int) {
        pagesToHold.insert(page)
    }

    /// Lets the held requests for `page` complete.
    func release(page: Int) {
        pagesToHold.remove(page)
        heldRequests = heldRequests.filter { $0.value != page }
    }

    /// Lets the held request for `page` that arrived first complete. Later ones stay held.
    func releaseOldestRequest(forPage page: Int) {
        guard let oldest = heldRequests.filter({ $0.value == page }).keys.min() else { return }

        heldRequests[oldest] = nil
    }

    /// Returns once `page` has been requested at least `count` times.
    func waitForRequest(page: Int, count: Int = 1) async {
        while requestedPages.count(where: { $0 == page }) < count, !Task.isCancelled {
            await Task.yield()
        }
    }

    /// Returns once a held request has been cancelled by its caller.
    func waitForCancelledRequest() async {
        while cancelledRequestCount == 0, !Task.isCancelled {
            await Task.yield()
        }
    }

    func fetchPhotos(page: Int) async throws -> [Photo] {
        requestedPages.append(page)
        // What a held request answers with is decided when it starts, as on a real server.
        let answer = pages[page] ?? []
        let error = error

        if pagesToHold.remove(page) != nil {
            let requestNumber = requestedPages.count
            heldRequests[requestNumber] = page
            while heldRequests[requestNumber] != nil {
                if Task.isCancelled {
                    heldRequests[requestNumber] = nil
                    cancelledRequestCount += 1
                    throw CancellationError()
                }
                await Task.yield()
            }
        }

        if let error {
            throw error
        }
        return answer
    }

    func searchPhotos(matching query: String, page: Int) async throws -> PhotoSearchPage {
        searches.append(Search(query: query, page: page))
        if let error {
            throw error
        }
        // A search has as many pages as were listed for its words.
        let pages = searchResults[query] ?? [:]
        return PhotoSearchPage(photos: pages[page] ?? [], pageCount: pages.keys.max() ?? 0)
    }
}

extension Photo {
    /// A photo that differs from others only by `id`.
    static func sample(id: String) -> Photo {
        Photo(
            id: id,
            title: "Photo \(id)",
            description: nil,
            size: PixelSize(width: 400, height: 300),
            placeholderColorHex: "#808080",
            imageURLs: ImageURLs(
                thumbnail: URL(filePath: "/thumbnail/\(id)"),
                small: URL(filePath: "/small/\(id)"),
                regular: URL(filePath: "/regular/\(id)"),
                full: URL(filePath: "/full/\(id)")
            ),
            author: Author(name: "Author \(id)", username: "author-\(id)"),
            likes: 0
        )
    }

    /// Photos with ids `"<first>"` to `"<last>"`.
    static func samples(_ range: ClosedRange<Int>) -> [Photo] {
        range.map { sample(id: String($0)) }
    }
}
