import Foundation

/// A photo as the app understands it, independent of any API or database format.
struct Photo: Identifiable, Hashable, Sendable {
    let id: String
    /// Short caption. Unsplash has no title field, so this is its `alt_description`.
    let title: String?
    /// Longer text written by the photographer. Often missing.
    let description: String?
    let size: PixelSize
    /// Dominant colour of the photo as `#rrggbb`, shown while the image loads.
    let placeholderColorHex: String?
    let imageURLs: ImageURLs
    let author: Author
    let likes: Int
}

extension Photo {
    struct PixelSize: Hashable, Sendable {
        let width: Int
        let height: Int
    }

    /// The same image in the sizes the app displays.
    struct ImageURLs: Hashable, Sendable {
        /// About 200 px wide.
        let thumbnail: URL
        /// About 400 px wide: grid cells.
        let small: URL
        /// About 1080 px wide: the detail screen.
        let regular: URL
        /// Full resolution.
        let full: URL

        /// The sizes a screen shows: the grid's and the detail screen's.
        /// Whoever keeps pictures for offline use keeps these.
        var shownOnScreens: [URL] { [small, regular] }
    }

    struct Author: Hashable, Sendable {
        let name: String
        let username: String
    }
}
