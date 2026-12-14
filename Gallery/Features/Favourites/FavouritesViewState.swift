/// Everything the favourites screen shows, as one value.
struct FavouritesViewState: Equatable {
    /// What fills the screen under the row of collections.
    enum Content: Equatable {
        /// Storage has not answered yet.
        case loading
        /// The favourites cannot be read. Not the same as having none.
        case unavailable(ErrorMessage)
        case empty
        /// There are favourites, but none in the collection that was chosen.
        case emptyCollection(name: String)
        /// The favourites, or those of the chosen collection, the one added last first.
        case photos([Photo])
    }

    var content: Content
    /// The row of collections above the grid. `nil` while there are no favourites to sort.
    var collectionsBar: FavouriteCollectionsBar?

    var photos: [Photo] {
        if case .photos(let photos) = content {
            return photos
        }
        return []
    }
}

/// The row of collections above the favourites: "All", then one chip per collection.
struct FavouriteCollectionsBar: Equatable {
    /// The one created first first.
    var collections: [PhotoCollection]
    /// The collection whose photos the grid shows. `nil` stands for "All".
    var selectedID: PhotoCollection.ID?

    var selected: PhotoCollection? {
        collections.first { $0.id == selectedID }
    }
}
