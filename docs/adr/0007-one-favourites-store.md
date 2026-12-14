# 0007. One FavouritesStore as the single source of truth

Status: Accepted

## Context
The detail heart, the gallery badge and the Favourites grid all show favourites, and a tap in one must show in the others at once. Two quick taps must reach the database in order, and a save can fail after its screen has gone.

## Decision
`FavouritesStore` is one `@MainActor` object for the whole app, made by `AppCoordinator`.
- It holds the favourites as photos, newest first, and publishes them with Combine. Since 0015 it holds their collections the same way.
- A change shows at once. The store then runs the save itself, after the one before it, so a tap just before leaving a screen is still saved.
- When nothing is being saved, what is shown is set to what storage holds. This one rule undoes a failed save.
- A failed save is sent on `failures`. `AppCoordinator` shows it as an alert, one at a time, on top of whatever screen is showing.
- `FavouritesAvailability` has three states: `loading`, `available`, `unavailable`. A broken database is never shown as "no favourites".
- Screens see the store through small protocols: `FavouritesStoring` (ids, toggle), `FavouritesListing` (photos, availability, remove) and, since collections were added, `FavouriteCollectionsManaging` (see 0015).

## Alternatives considered
- Each screen reads the database itself: the list could be read before a save lands and disagree with the hearts.
- Saving from the screen's task: leaving the screen could cancel the save.

## What it improves
- Code quality: one undo rule covers a failed save, two failed saves and a tap during the first read.
- Maintainability: screens depend on a small protocol, not on Core Data.
- Scalability: a new screen with a heart only needs `FavouritesStoring`.

## Trade-offs
- The store is the most complex type in the app.
- A heart can show a change that is later undone.

## Where to look
- `Gallery/Core/Favourites/FavouritesStore.swift`: `run(_:)`, `save(_:)` and the undo rule.
- `Gallery/Core/Favourites/FavouritesStoring.swift`: the protocol for screens with a heart.
- `Gallery/Core/Favourites/FavouritesListing.swift`: the protocol for the list and `FavouritesAvailability`.
- `Gallery/App/AppCoordinator.swift`: makes the store and shows the alert.
- `GalleryTests/Favourites/FavouritesStoreTests.swift`: order, undo and read state tests.
