import Combine

/// Describes what the favourites screen should show, from the favourites the whole app shares.
///
/// It keeps no list of its own: a heart tapped on any screen reaches this one through the store.
@MainActor
final class FavouritesViewModel: FavouritesViewModeling, PhotoListSource {
    @Published private(set) var state = FavouritesViewState.loading

    var statePublisher: AnyPublisher<FavouritesViewState, Never> { $state.eraseToAnyPublisher() }

    var photos: [Photo] { state.photos }
    var photosPublisher: AnyPublisher<[Photo], Never> {
        $state.map(\.photos).removeDuplicates().eraseToAnyPublisher()
    }

    private let favourites: any FavouritesListing

    init(favourites: any FavouritesListing) {
        self.favourites = favourites

        favourites.favouritesPublisher
            .combineLatest(favourites.availabilityPublisher)
            .map(Self.state)
            .removeDuplicates()
            .assign(to: &$state)
    }

    func remove(id: Photo.ID) async {
        await favourites.remove(id: id)
    }

    private static func state(photos: [Photo], availability: FavouritesAvailability) -> FavouritesViewState {
        // Photos are shown whenever there are some: a favourite made while storage could not be read
        // is on screen until its save has failed.
        guard photos.isEmpty else { return .photos(photos) }

        switch availability {
        case .loading:
            return .loading
        case .available:
            return .empty
        case .unavailable:
            return .unavailable(.favouritesUnavailable)
        }
    }
}
