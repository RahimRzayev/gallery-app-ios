# 0014. Dependencies created once and passed through initialisers

Status: Accepted

## Context
Screens need the photo service, the image loader and the favourites. If each screen reached for a global, tests could not swap in a stub and two screens could end up with different caches. The image loader and the favourites must be one shared instance each.

## Decision
- `AppDependencies` is a `Sendable` struct with the long-lived services: `photoService`, `imageLoader`, `favouritesRepository` and `imageKeeper`.
- `AppDependencies.live()` builds the real ones once, when `SceneDelegate` connects the scene.
- `AppCoordinator` receives it, makes the one `FavouritesStore`, and passes what each tab needs to its coordinator's initialiser. Coordinators pass it on to view models and view controllers.
- Every service is passed as a protocol type, so a test builds any type with stubs.
- The app defines no singletons of its own.

## Alternatives considered
- Singletons such as `ImageLoader.shared`: hidden dependencies that tests cannot replace.
- A dependency injection container or library: more machinery than one struct for a handful of services.
- Property injection after creation: a type could be used before its dependencies are set.

## What it improves
- Code quality: an initialiser lists everything a type uses.
- Maintainability: the real wiring sits in one function, `live()`.
- Scalability: a new service is one more field passed down the same path.

## Trade-offs
- Coordinators pass values they do not use themselves to the screens below them.
- `FavouritesStore` is made in `AppCoordinator.init` from the repository and image keeper, so it is not one of the fields of `AppDependencies`. A test swaps its storage, not the store itself.
- System shared objects are still used as defaults: `URLSessionHTTPClient` defaults to `URLSession.shared`, and the Core Data model is loaded once in a private static.

## Where to look
- `Gallery/App/AppDependencies.swift`: the struct and `live()`.
- `Gallery/App/SceneDelegate.swift`: where `live()` is called.
- `Gallery/App/AppCoordinator.swift`: the store and the tab coordinators.
- `Gallery/Features/Gallery/GalleryCoordinator.swift`: dependencies handed to the screen.
- `GalleryTests/App/AppCoordinatorTests.swift`: the root flow built with stubs.
