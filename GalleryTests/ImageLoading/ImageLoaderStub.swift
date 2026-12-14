@testable import Gallery
import UIKit

/// An image loader a test fills by hand.
///
/// With nothing set it has nothing in memory and answers every request with a blank image.
struct ImageLoaderStub: ImageLoader {
    private struct NoImage: Error {}

    /// What is in memory already.
    var cachedImages: [URL: UIImage] = [:]
    /// What loading answers with. A URL that is not listed gets a blank image.
    var loadedImages: [URL: UIImage] = [:]
    /// When true, a URL that is not listed in `loadedImages` fails to load.
    var failsUnlistedURLs = false

    func cachedImage(for url: URL) -> UIImage? {
        cachedImages[url]
    }

    func image(for url: URL) async throws -> UIImage {
        if let image = loadedImages[url] {
            return image
        }
        if failsUnlistedURLs {
            throw NoImage()
        }
        return UIImage()
    }
}

extension UIImage {
    /// One point of `color`. Two blank images count as the same picture to an image view; two colours do not.
    static func solid(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }
}
