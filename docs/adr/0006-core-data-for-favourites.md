# 0006. Core Data for favourites, with a full copy of each photo

Status: Accepted

## Context
The brief asks for favourites stored on the device and prefers Core Data. The Favourites tab must work without asking Unsplash again (50 requests per hour). Managed objects are tied to their context's queue and are not `Sendable`.

## Decision
- `CoreDataFavouritesRepository` implements the `FavouritesRepository` protocol, which speaks only `Photo` and `Photo.ID`.
- Each favourite is a `FavouritePhoto` row holding a full copy of the photo: texts, size, colour, four image addresses, author, likes, and `addedAt`.
- All work runs on one background context inside `perform`. Managed objects are turned into `Photo` values before they leave that block.
- The model declares `id` unique, and the merge policy keeps the stored row, so adding twice keeps one.
- A failed save is rolled back, so a later save cannot write it.
- The database opens in the background at launch, in Application Support. If it cannot open, every call throws; nothing crashes.

## Alternatives considered
- Storing only ids: the list would need one request per favourite.
- Checking "is it there?" before inserting: an earlier version did this, but it only protects one context. The uniqueness constraint replaced it.
- SwiftData: the brief prefers Core Data.

## What it improves
- Code quality: the rest of the app never imports Core Data.
- Maintainability: replacing the storage touches one file and its tests.
- Scalability: a schema change is a new model version, which Core Data migrates when it opens the file.

## Trade-offs
- The row duplicates data Unsplash already has, and it can go out of date.
- The pictures are not in the database; they are files (see 0009).
- A failed open is not retried until the next launch.

## Where to look
- `Gallery/Core/Favourites/CoreDataFavouritesRepository.swift`: the context, merge policy and rollback.
- `Gallery/Core/Favourites/FavouritePhotoEntity.swift`: the row and its mapping to `Photo`.
- `Gallery/Core/Persistence/PersistentStore.swift`: opening the store in the background.
- `Gallery/Core/Persistence/Gallery.xcdatamodeld/Gallery.xcdatamodel/contents`: the first version of the schema and its uniqueness rule. The second version adds collections (see 0015).
- `GalleryTests/Favourites/CoreDataFavouritesRepositoryTests.swift`: tests on real database files.
