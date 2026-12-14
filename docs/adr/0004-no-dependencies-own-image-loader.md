# 0004. No third-party dependencies; an own image loader

Status: Accepted

## Context
The grid loads many images while the person scrolls, and a reused cell can stop wanting its image at any moment. The app needs a memory cache, a disk cache and cancellation, with no third-party package in the app target.

## Decision
`CachedImageLoader` is an actor on top of `HTTPClient` and `URLSession`. It looks in memory, then on disk, then on the network.
- Requests for one image share one download. The download is cancelled once every caller waiting for it has cancelled.
- `cachedImage(for:)` answers from memory without waiting, so a reused cell shows an image in the same frame.
- Images are decoded off the main thread with `byPreparingForDisplay()`.
- `ImageMemoryCache` wraps an `NSCache` limited to 100 MB of decoded size (width × height × 4).
- `DiskImageStore` keeps files named by the SHA-256 of their URL. `trim()` cuts the folder to 200 MB, least recently used first, once per launch.
- Images use their own `URLSession` with no `URLCache`, so a file is not stored twice.

## Alternatives considered
- An image library such as Kingfisher or SDWebImage: a dependency to justify, and the parts worth understanding (sharing, cancellation, caching) would be hidden.
- `URLCache` alone: it does not share a running download or decode off the main thread.

## What it improves
- Code quality: each part is small and tested with a network stub and temporary folders.
- Maintainability: no package versions to update; Xcode alone builds the project.
- Scalability: keeping pictures offline was added to the same loader later (see 0009).

## Trade-offs
- Fewer features than a library, for example no downsampling. Screens ask for the server-sized `small` or `regular` URL instead.
- The cache code is the project's to maintain.

## Where to look
- `Gallery/Core/ImageLoading/CachedImageLoader.swift`: `joinLoad(for:)`, `waiterDidCancel`, `decode`.
- `Gallery/Core/ImageLoading/ImageMemoryCache.swift`: the cost of a decoded image.
- `Gallery/Core/ImageLoading/DiskImageStore.swift`: file names and `trim()`.
- `Gallery/App/AppDependencies.swift`: the image session and the trim at launch.
- `GalleryTests/ImageLoading/CachedImageLoaderTests.swift`: sharing and cancellation tests.
