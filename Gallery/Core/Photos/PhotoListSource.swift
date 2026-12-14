import Combine

/// A list of photos that may change while it is shown.
///
/// The detail screen pages through "the list the person came from" by this protocol alone,
/// so it works the same over the gallery feed and over the favourites.
@MainActor
protocol PhotoListSource: AnyObject {
    /// The list as it is now.
    var photos: [Photo] { get }

    /// The list at once, then every later version of it.
    var photosPublisher: AnyPublisher<[Photo], Never> { get }
}
