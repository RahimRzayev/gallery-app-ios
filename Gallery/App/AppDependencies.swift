import Foundation

/// The long-lived services of the app. Built once at launch and handed down to the coordinators,
/// so no screen reaches for a global.
struct AppDependencies: Sendable {
    /// The feed and the search. One service answers both, with the same key and the same errors.
    let photoService: any PhotoService & PhotoSearchService
    let imageLoader: any ImageLoader
    let favouritesRepository: any FavouritesRepository & FavouriteCollectionsRepository
    /// Keeps the pictures of favourites on the device. `nil` leaves them to the image cache.
    let imageKeeper: (any ImageKeeping)?

    init(
        photoService: any PhotoService & PhotoSearchService,
        imageLoader: any ImageLoader,
        favouritesRepository: any FavouritesRepository & FavouriteCollectionsRepository,
        imageKeeper: (any ImageKeeping)? = nil
    ) {
        self.photoService = photoService
        self.imageLoader = imageLoader
        self.favouritesRepository = favouritesRepository
        self.imageKeeper = imageKeeper
    }
}

extension AppDependencies {
    /// The real services: Unsplash over the network, images cached in the caches folder,
    /// favourites in a database in Application Support.
    static func live() -> AppDependencies {
        let accessKey = try? AppConfiguration.load().unsplashAccessKey

        // Images get their own session without `URLCache`: `DiskImageStore` already keeps them,
        // and caching in both places would store every image twice.
        let imageSessionConfiguration = URLSessionConfiguration.default
        imageSessionConfiguration.urlCache = nil
        imageSessionConfiguration.requestCachePolicy = .reloadIgnoringLocalCacheData

        // Two folders: the cache, which the system may clear, and Application Support for the pictures
        // of favourites, which it never clears.
        let imageStore = DiskImageStore(
            directory: URL.cachesDirectory.appending(path: "Images"),
            keptDirectory: URL.applicationSupportDirectory.appending(path: "FavouriteImages")
        )
        // The store only shrinks when asked to. Once per launch is enough, and it need not delay the first screen.
        Task(priority: .utility) {
            await imageStore.trim()
        }

        let imageLoader = CachedImageLoader(
            httpClient: URLSessionHTTPClient(session: URLSession(configuration: imageSessionConfiguration)),
            diskStore: imageStore
        )

        return AppDependencies(
            photoService: makePhotoService(accessKey: accessKey, httpClient: URLSessionHTTPClient()),
            imageLoader: imageLoader,
            // Application Support, not Caches: favourites are the person's own data. The system never
            // clears this folder to free space, and it is part of the device backup.
            favouritesRepository: CoreDataFavouritesRepository(
                storeURL: URL.applicationSupportDirectory.appending(path: "Gallery.sqlite")
            ),
            imageKeeper: imageLoader
        )
    }

    /// - Parameter accessKey: The Unsplash access key, or `nil` when the project was built without one.
    static func makePhotoService(
        accessKey: String?,
        httpClient: any HTTPClient
    ) -> any PhotoService & PhotoSearchService {
        guard let accessKey else {
            return MissingAccessKeyPhotoService()
        }
        return UnsplashPhotoService(httpClient: httpClient, accessKey: accessKey)
    }
}

/// The photo feed of an app built without an access key: every request fails the way a rejected key does,
/// so a fresh clone shows "check your key" instead of crashing or sending a request that cannot succeed.
struct MissingAccessKeyPhotoService: PhotoService, PhotoSearchService {
    func fetchPhotos(page: Int) async throws -> [Photo] {
        throw NetworkError.unauthorized
    }

    func searchPhotos(matching query: String, page: Int) async throws -> PhotoSearchPage {
        throw NetworkError.unauthorized
    }
}
