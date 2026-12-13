import UIKit

/// Turns an image URL into a ready-to-display image.
protocol ImageLoader: Sendable {
    func image(for url: URL) async throws -> UIImage
}
