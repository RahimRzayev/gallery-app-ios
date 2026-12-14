import Foundation

/// Holds on to chosen images for good, where the image cache may lose any image at any time.
///
/// The system clears an app's cache when the device runs short of space, and the cache trims itself.
/// The pictures of favourites are kept apart from it, so the favourites can be looked at offline.
protocol ImageKeeping: Sendable {
    /// Makes the images at `urls` the kept ones: those not kept yet are taken from the cache or
    /// downloaded, and kept images that are not listed are given up.
    ///
    /// An image that cannot be downloaded now is left out without an error; the next call tries again.
    func keepOnly(_ urls: [URL]) async
}
