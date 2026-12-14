# 0015. Collections of favourites, as a second version of the data model

Status: Accepted

## Context
With many favourites the Favourites tab becomes one long grid. People sort photos into named groups: nature, people, trips. The released app already has databases on devices, written with the first version of the data model, and they must keep opening. The store (0007) already owns "show at once, save in order, undo on failure" for favourites; collections need the same promise.

## Decision
- A collection is a named group of favourites. A favourite can be in several collections or in none. Names may repeat; a collection is told apart by its id.
- The data model has a second version, `Gallery 2`. It adds a `PhotoCollection` entity (id, name, creation date) with a many-to-many relationship to `FavouritePhoto`. The first version is never edited.
- Both sides of the relationship use the Nullify delete rule. Deleting a collection keeps its photos as favourites. Deleting a favourite takes it out of every collection.
- Core Data upgrades an existing database on its own when it opens it (lightweight migration): the change only adds an entity and an optional relationship.
- `FavouriteCollectionsRepository` is a second protocol on the same Core Data repository, so both use one context and one queue.
- `FavouritesStore` keeps the collections next to the favourites and runs their changes through the same queue. A change shows at once and is undone if saving fails.
- The screen knows the store as `FavouriteCollectionsManaging`. The chosen collection is remembered by `FavouritesViewModel` only: it is a way of looking, not data.
- The row of collections is the header of the photo grid. It is hidden while there are no favourites, and stays visible over a collection that is still empty.

## Alternatives considered
- A `collectionName` text attribute on each favourite: one collection per photo, and renaming would rewrite every row.
- Editing the first model version in place: every database written by the released app would stop opening.
- A separate store object for collections: removing a favourite changes both lists, and two stores would each need to undo their half when the save fails.
- A second tab or a separate "Albums" screen: more navigation for something that is a filter on a list already on screen.
- A row of chips as its own collection-view section: the photos would stop being section 0, which the grid's "return to the photo" code relies on.

## What it improves
- Code quality: one place decides what "a photo left the favourites" means for collections, and the database enforces it too.
- Maintainability: the next schema change follows the same path, a new model version and a migration test.
- Scalability: the grid filters photos it already holds in memory; no new fetch per chip.

## Trade-offs
- Collections live on one device only, like the favourites.
- The chosen collection is forgotten when the app restarts.
- Collections cannot be reordered, and a photo is added to them one at a time.
- A database upgraded to the second version cannot be opened by the first version of the app.

## Where to look
- `Gallery/Core/Persistence/Gallery.xcdatamodeld`: both model versions; `.xccurrentversion` names the current one.
- `Gallery/Core/Favourites/PhotoCollectionEntity.swift` and `FavouritePhotoEntity.swift`: the two rows and their relationship.
- `Gallery/Core/Favourites/CoreDataFavouritesRepository.swift`: the collection methods.
- `Gallery/Core/Favourites/FavouritesStore.swift`: collections kept in step with storage.
- `Gallery/Features/Favourites/CollectionChipsView.swift` and `FavouritesViewController+Collections.swift`: the row of chips, the photo menu, the questions.
- `GalleryTests/Favourites/PersistentStoreMigrationTests.swift`: a database written with the first model version opens, keeps its favourites and takes collections.
- `GalleryTests/Favourites/FavouriteCollectionsRepositoryTests.swift`: the same rules checked against Core Data and against the in-memory stand-in used by other tests.
