import Combine

/// Which photos are favourites, shared by every screen that shows or changes that.
///
/// Screens depend on this instead of on storage, so a heart tapped on one screen shows on the others.
@MainActor
protocol FavouritesStoring: AnyObject {
    /// The ids of the favourites: the current set at once, then every change.
    var favouriteIDsPublisher: AnyPublisher<Set<Photo.ID>, Never> { get }

    /// Reasons a change could not be saved. Each is to be shown once, then forgotten.
    var failures: AnyPublisher<ErrorMessage, Never> { get }

    /// Reads the favourites from storage. Call at launch.
    func load() async

    /// Makes `photo` a favourite if it is not one, and stops it being one if it is.
    ///
    /// The change shows at once. This returns when saving it has succeeded or failed; a change that
    /// failed is undone as soon as no other change is still being saved.
    func toggle(_ photo: Photo) async
}
