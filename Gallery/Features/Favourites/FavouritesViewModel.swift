import Combine

/// Describes what the favourites screen should show, from the favourites the whole app shares.
///
/// It keeps no list of its own: a heart tapped on any screen reaches this one through the store.
/// The one thing it does remember is which collection the person is looking at.
@MainActor
final class FavouritesViewModel: FavouritesViewModeling {
    @Published private(set) var state = FavouritesViewState(content: .loading)

    var statePublisher: AnyPublisher<FavouritesViewState, Never> { $state.eraseToAnyPublisher() }

    /// The photos on screen now: all favourites, or those of the chosen collection.
    var photos: [Photo] { state.photos }

    private let favourites: any FavouritesListing
    private let collections: any FavouriteCollectionsManaging
    /// `nil` stands for "All".
    @Published private var selectedCollectionID: PhotoCollection.ID?

    init(favourites: any FavouritesListing, collections: any FavouriteCollectionsManaging) {
        self.favourites = favourites
        self.collections = collections

        favourites.favouritesPublisher
            .combineLatest(
                favourites.availabilityPublisher,
                collections.collectionsPublisher,
                $selectedCollectionID
            )
            .map(Self.state)
            .removeDuplicates()
            .assign(to: &$state)
    }

    func remove(id: Photo.ID) async {
        await favourites.remove(id: id)
    }

    func selectCollection(id: PhotoCollection.ID?) {
        selectedCollectionID = id
    }

    func createCollection(named name: String, holding photoID: Photo.ID?) async {
        guard let id = await collections.createCollection(named: name), let photoID else { return }

        await collections.addPhoto(id: photoID, toCollection: id)
    }

    func renameCollection(id: PhotoCollection.ID, to name: String) async {
        await collections.renameCollection(id: id, to: name)
    }

    func deleteCollection(id: PhotoCollection.ID) async {
        await collections.deleteCollection(id: id)
    }

    func addPhoto(id: Photo.ID, toCollection collectionID: PhotoCollection.ID) async {
        await collections.addPhoto(id: id, toCollection: collectionID)
    }

    func removePhoto(id: Photo.ID, fromCollection collectionID: PhotoCollection.ID) async {
        await collections.removePhoto(id: id, fromCollection: collectionID)
    }

    private static func state(
        photos: [Photo],
        availability: FavouritesAvailability,
        collections: [PhotoCollection],
        selectedCollectionID: PhotoCollection.ID?
    ) -> FavouritesViewState {
        // Photos are shown whenever there are some: a favourite made while storage could not be read
        // is on screen until its save has failed.
        guard !photos.isEmpty else {
            switch availability {
            case .loading:
                return FavouritesViewState(content: .loading)
            case .available:
                return FavouritesViewState(content: .empty)
            case .unavailable:
                return FavouritesViewState(content: .unavailable(.favouritesUnavailable))
            }
        }

        // A collection that was deleted while it was chosen is no longer among them: back to "All".
        var bar = FavouriteCollectionsBar(collections: collections, selectedID: selectedCollectionID)
        guard let selected = bar.selected else {
            bar.selectedID = nil
            return FavouritesViewState(content: .photos(photos), collectionsBar: bar)
        }

        let chosen = photos.filter { selected.photoIDs.contains($0.id) }
        return FavouritesViewState(
            content: chosen.isEmpty ? .emptyCollection(name: selected.name) : .photos(chosen),
            collectionsBar: bar
        )
    }
}
