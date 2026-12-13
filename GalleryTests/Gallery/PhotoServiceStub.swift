import Foundation
@testable import Gallery

/// Stands in for the photo feed: serves canned pages and remembers which pages were asked for.
///
/// A page put on hold keeps its request waiting until released, which lets a test act while
/// that request is in flight without relying on timing.
actor PhotoServiceStub: PhotoService {
    private(set) var requestedPages: [Int] = []

    private var pages: [Int: [Photo]]
    private var error: (any Error)?
    private var heldPages: Set<Int> = []

    /// - Parameter pages: Photos by page number. A page that is not listed is empty.
    init(pages: [Int: [Photo]] = [:], error: (any Error)? = nil) {
        self.pages = pages
        self.error = error
    }

    /// Makes every later request fail with `error`, or succeed again when it is `nil`.
    func fail(with error: (any Error)?) {
        self.error = error
    }

    func setPage(_ page: Int, to photos: [Photo]) {
        pages[page] = photos
    }

    func hold(page: Int) {
        heldPages.insert(page)
    }

    func release(page: Int) {
        heldPages.remove(page)
    }

    /// Returns once `page` has been requested at least `count` times.
    func waitForRequest(page: Int, count: Int = 1) async {
        while requestedPages.count(where: { $0 == page }) < count {
            await Task.yield()
        }
    }

    func fetchPhotos(page: Int) async throws -> [Photo] {
        requestedPages.append(page)
        // What a held request answers with is decided when it starts, as on a real server.
        let answer = pages[page] ?? []
        let error = error

        while heldPages.contains(page) {
            await Task.yield()
        }

        if let error {
            throw error
        }
        return answer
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
