import UIKit

/// Turns an image URL into a ready-to-display image.
protocol ImageLoader: Sendable {
    /// The image for `url` if it is already in memory. Never waits, so a cell can show it in the
    /// same frame instead of flashing a placeholder.
    func cachedImage(for url: URL) -> UIImage?

    /// Loads the image for `url`, from cache when possible.
    func image(for url: URL) async throws -> UIImage
}
