# Gallery

An iOS image gallery app that browses photos from the [Unsplash API](https://unsplash.com/developers) and lets you mark favourites, which are stored on the device.

Author: [Rahim Rzayev](https://github.com/RahimRzayev)

> Work in progress. Sections marked _coming_ are filled in as each feature is merged.

## Features

- Photo grid: square thumbnails, 3 columns on an iPhone and more on wider screens
  - Loads 30 photos per page; the next page is requested ten photos before the end of the list
  - Pull to refresh
  - Loading, empty and error states, each error with its own explanation and a way to retry
- Photo detail: the picture with its title, author and description
  - Swipe sideways through the photos of the grid; more photos load as the end of the list comes near
  - The picture the grid showed appears at once and is replaced by a sharper one when it has loaded
  - A heart marks the photo as a favourite. Favourites are stored on the device with Core Data and survive a restart
- Favourites list — _coming_
- Dynamic Type, VoiceOver labels, light and dark appearance, iPhone and iPad in both orientations

## Requirements

- Xcode 16 or later (Swift 6 language mode); developed with Xcode 27.2
- iOS 17.0 or later
- [SwiftLint](https://github.com/realm/SwiftLint) (optional; the build prints a warning when it is missing)

## Configuration

The app needs a free Unsplash Access Key.

1. Register at <https://unsplash.com/developers> and create an application.
2. Copy the example secrets file:
   ```sh
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```
3. Open `Config/Secrets.xcconfig` and replace `paste_your_access_key_here` with your Access Key.

`Config/Secrets.xcconfig` is ignored by git, so the key never reaches the repository.

Without a key the app still builds and runs; the gallery then explains that a key is needed and sends no requests.

The key is copied into the app bundle at build time. That is fine for a demo key; a production app would keep the key on a server and proxy the requests.

## Running

1. Open `Gallery.xcodeproj` in Xcode.
2. Select the `Gallery` scheme and an iOS 17+ simulator.
3. Press **Run** (⌘R). Press **Test** (⌘U) to run the unit tests.

The unit tests never use the network: the test scheme sets a flag that keeps the app's screens off while it hosts the tests.

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) and committed, so XcodeGen is only needed when the project structure changes:

```sh
xcodegen generate
```

## Architecture

MVVM + Coordinator, built with programmatic UIKit.

- **Coordinators** own navigation. `AppCoordinator` builds the tab bar and starts one coordinator per tab. `GalleryCoordinator` opens the detail screen when the grid reports a tapped photo.
- **ViewModels** hold screen state and logic and know nothing about UIKit views.
  - `GalleryViewModel` publishes one `GalleryViewState` value (content + end-of-list state) through Combine; the view controller draws whatever that value says.
  - The view controller knows it only as the `GalleryViewModeling` protocol.
  - Its inputs are `async` methods, so tests simply `await` them. The view controller owns the tasks and cancels them when it goes away.
  - It drops photos the feed repeats on a later page (a diffable data source crashes on duplicate ids), skips a page made only of repeats, and ignores a page that arrives after a refresh replaced the list. After three pages of repeats in a row it treats the feed as finished, so a feed that only repeats itself cannot use up the request quota.
  - When two loads of the first page overlap, the one started last decides what is shown.
  - A load whose task was cancelled is never shown as an error; the screen goes back to what it showed before.
- **The detail screen** is a `UIPageViewController` with one page per photo.
  - `PhotoPagerViewModel` pages through a `PhotoListSource`: a protocol with the current photos and a publisher of them. The gallery's view model conforms to it, so the pager never learns where the photos come from.
  - It finds photos by id, never by a remembered position, because the list grows while it is paged through.
  - The page controller remembers which pages are next to the current one, including "none" at the end of the list. When the list grows, the pager makes it ask again; otherwise photos that arrive later could not be swiped to.
  - Showing a photo near the end asks the grid for its next page. The grid owns that load, so it still arrives when the detail screen has been closed. If that page failed to load, arriving at the last photo tries it once more.
  - Each page has its own `PhotoDetailViewModel` (texts, picture addresses, whether the photo is a favourite).
- **Favourites** are shared through `FavouritesStore`, one object for the whole app, known to the screens as the `FavouritesStoring` protocol.
  - It publishes the set of favourite ids with Combine. A heart tapped on one screen shows on every other screen.
  - A tap shows at once and is saved afterwards. If the save fails, the heart goes back and an alert explains.
  - The store runs its own saves, one after the other in the order of the taps. Two quick taps cannot reach storage in the wrong order, and a heart tapped just before leaving a screen is still saved.
  - The alert is shown by `AppCoordinator`, not by the screen with the heart: the save can fail after that screen has gone.
- **Views** are a `UICollectionView` with a compositional layout and a diffable data source keyed by photo id. The column count comes from the available width, not from the device type.
- **Dependencies** are created once in `AppDependencies` and passed down through the coordinators' initialisers.
- **Services** sit behind protocols, so each one can be replaced in tests.
  - `PhotoService` loads the feed. `UnsplashPhotoService` implements it on top of `HTTPClient`, a one-method protocol over `URLSession`.
  - API responses are decoded into `UnsplashPhotoDTO` and converted to the app's own `Photo` model, so an API change stays in one file.
  - Failures are mapped to `NetworkError` (`offline`, `unauthorized`, `rateLimited`, …). A cancelled request stays a `CancellationError`, so screens can ignore it.
  - `ImageLoader` turns a URL into an image. `CachedImageLoader` looks in memory, then on disk, then on the network. No third-party image library is used.
    - Requests for one image share a single download; the download is cancelled once every caller waiting for it has cancelled, so cells scrolled off screen stop using the network.
    - An image already in memory is returned synchronously, so reused cells do not flash a placeholder.
    - Images are decoded off the main thread; memory is bounded by decoded size and the disk folder is trimmed least-recently-used first.
  - `FavouritesRepository` keeps the photos a person marked as favourites. `CoreDataFavouritesRepository` implements it with Core Data.
    - Each favourite is stored as a full copy of the photo's details (texts, sizes, image addresses, author), so the list needs no request to Unsplash. The pictures themselves are not in the database: they come from the image cache, which the system may clear, so offline an old favourite can show only its placeholder colour.
    - The rest of the app only ever sees `Photo` values; managed objects never leave the repository.
    - All work runs on one background context, so the main thread is never blocked and two changes cannot interleave.
    - A photo's id is unique in the database itself. Adding a favourite again keeps the stored one, with the date it was first added.
    - The database opens in the background at launch. If it cannot be opened, every call reports the error; the app does not crash.
    - The database file lives in Application Support: the system does not clear it to free space, and it is part of the device backup.

A fuller overview and the reasons behind each decision — _coming_

## Assumptions and extras

_Coming: assumptions made and features added beyond the brief._

## Project structure

```
Gallery/
  App/          App entry point, scene lifecycle, root coordinator, dependencies
  Core/         Code shared between features: models, networking, photo service, image loading, favourites storage, error messages, configuration
  Features/     One folder per screen flow
  Resources/    Assets and Info.plist
GalleryTests/   Unit tests (Swift Testing)
Config/         Build configuration and secrets template
```

## Screenshots

_Coming._

## Git workflow

- Gitflow: `main` holds the final submission, `develop` is the integration branch, each feature lives on `feature/<name>` and is merged through a pull request.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/), written in the past tense: `feat(gallery): added pagination`.
