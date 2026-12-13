@testable import Gallery
import UIKit

/// An image loader with nothing cached that answers every request with a blank image.
struct ImageLoaderStub: ImageLoader {
    func cachedImage(for url: URL) -> UIImage? {
        nil
    }

    func image(for url: URL) async throws -> UIImage {
        UIImage()
    }
}
