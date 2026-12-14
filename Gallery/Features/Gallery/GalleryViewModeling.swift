import Combine

/// What the gallery screen needs from its view model: a stream of states to draw and the things a person can do.
///
/// The screen depends on this instead of on `GalleryViewModel`, so it knows nothing about where photos
/// come from and can be driven by a stand-in.
@MainActor
protocol GalleryViewModeling: AnyObject {
    /// What the screen should show: the current state at once, then every change.
    var statePublisher: AnyPublisher<GalleryViewState, Never> { get }

    /// Reasons a refresh failed while photos stayed on screen. Each is to be shown once, then forgotten.
    var refreshFailures: AnyPublisher<ErrorMessage, Never> { get }

    /// Loads the feed from its start. Also the way out of a failed first load.
    func loadFirstPage() async

    /// Replaces the list with the current first page. The photos on screen stay until it arrives,
    /// and stay for good if it does not.
    func refresh() async

    /// Call when the photo at `displayedIndex` comes on screen.
    func loadNextPageIfNeeded(displayedIndex: Int) async

    /// Asks again for a next page that failed. Scrolling alone never does, so a failing feed is not hammered.
    func retryNextPage() async
}
