# 0009. Pictures of favourites kept outside the cache

Status: Accepted

## Context
The database holds each favourite's details but not its pictures (see 0006). Those sit in the image cache, which the app trims and the system may clear when space runs low. Offline, a favourite could then show only its placeholder colour.

## Decision
- `ImageKeeping` has one method, `keepOnly(_:)`: keep exactly these pictures. `CachedImageLoader` implements it.
- Kept files move from the cache folder to `FavouriteImages` in Application Support, which the system never clears. That folder is excluded from the device backup, since every file can be downloaded again.
- A picture not on disk is loaded the same way as for a screen, sharing a download that is already running. An error page fails the same checks and is never kept.
- A picture that cannot be downloaded now is kept as soon as a screen loads it.
- A released picture goes back to the cache, not to the bin, so a photo un-hearted by mistake can be hearted again offline.
- `FavouritesStore` sends the grid and detail sizes of what storage holds, after every change, one list at a time. While storage cannot be read, nothing is given up.

## Alternatives considered
- Sparing kept files from `trim()` only: the system can still clear the whole cache folder.
- Image data in the Core Data row: a much larger database, and a second copy of a file the loader already has.

## What it improves
- Code quality: the store says which pictures to keep; the loader decides how.
- Maintainability: one protocol method between storage and images.
- Scalability: sending the whole list each time repairs anything a previous run missed.

## Trade-offs
- Two sizes per favourite use device space that the system will not free.
- `keepOnly` calls run one after another, so a long download delays the next list.

## Where to look
- `Gallery/Core/ImageLoading/ImageKeeping.swift`: the protocol.
- `Gallery/Core/ImageLoading/CachedImageLoader.swift`: `keepOnly(_:)` and `keep(_:)`.
- `Gallery/Core/ImageLoading/DiskImageStore.swift`: `keep(_:)`, `releaseKept(except:)`, the backup flag.
- `Gallery/Core/Favourites/FavouritesStore.swift`: `keepPicturesOfStoredFavourites()`.
- `Gallery/Core/Models/Photo.swift`: `shownOnScreens`.
