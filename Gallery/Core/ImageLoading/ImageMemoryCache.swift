import UIKit

/// Decoded images kept in memory, bounded by their total decoded size.
///
/// `@unchecked Sendable` — safety invariant: the only stored state is an `NSCache`, which Apple documents
/// as safe to read and write from any thread without locking, and it is never replaced after `init`.
/// The compiler cannot see that guarantee because `NSCache` is not annotated `Sendable`.
/// Remove `@unchecked` if a future SDK adds that annotation.
final class ImageMemoryCache: @unchecked Sendable {
    private let cache = NSCache<NSURL, UIImage>()

    /// - Parameter byteLimit: Upper bound for the decoded images kept. The system may evict earlier.
    init(byteLimit: Int) {
        cache.totalCostLimit = byteLimit
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ image: UIImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL, cost: Self.decodedByteCount(of: image))
    }

    /// A decoded image takes width × height × 4 bytes, however small its file is.
    private static func decodedByteCount(of image: UIImage) -> Int {
        Int(image.size.width * image.scale * image.size.height * image.scale) * 4
    }
}
