# 0010. Swift 6 language mode

Status: Accepted

## Context
The app runs network, disk and database work while the person scrolls, and several screens share the favourites. Data races in such code are hard to find by testing. Swift 6 language mode turns the compiler's data-race checks into errors. Turning it on later would mean fixing every feature after the fact.

## Decision
The project has set `SWIFT_VERSION: "6.0"` since it was first set up.
- UI types run on the main actor: view controllers through UIKit, and coordinators, view models, `FavouritesStore` and the list protocols through `@MainActor`.
- `CachedImageLoader` and `DiskImageStore` are actors. Their state is touched one call at a time without locks.
- `CoreDataFavouritesRepository` is a class whose work runs inside its context's `perform`; only `Photo` values leave it.
- Models and service protocols are `Sendable`: `Photo`, `NetworkError`, `ErrorMessage`, `HTTPClient`, `PhotoService`, `ImageLoader`, `FavouritesRepository`.
- Two documented escape hatches: `@unchecked Sendable` on `ImageMemoryCache`, which only wraps an `NSCache`, and `nonisolated(unsafe)` on the shared Core Data model, which is never changed after loading. Each says when it can be removed.

## Alternatives considered
- Swift 5 mode: builds with fewer complaints, but races would only show up at run time.
- Swift 5 mode with warnings: warnings are easy to leave in place.

## What it improves
- Code quality: the compiler checks which thread touches which state.
- Maintainability: a new type that shares state must say how it is safe.
- Scalability: new async features start from a checked base.

## Trade-offs
- Core Data and `NSCache` are not marked `Sendable`, so two places need an explained exception.
- Some code is shaped by the checker, for example converting managed objects inside `perform`.

## Where to look
- `project.yml`: `SWIFT_VERSION`.
- `Gallery/Core/ImageLoading/CachedImageLoader.swift`: an actor with shared loads.
- `Gallery/Core/ImageLoading/ImageMemoryCache.swift`: the `@unchecked Sendable` reason.
- `Gallery/Core/Persistence/PersistentStore.swift`: the `nonisolated(unsafe)` reason.
- `Gallery/Core/Favourites/FavouritesStore.swift`: a `@MainActor` class.
