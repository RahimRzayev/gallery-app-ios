# Gallery

An iOS image gallery app that browses photos from the [Unsplash API](https://unsplash.com/developers) and lets you mark favourites, which are stored on the device.

Author: [Rahim Rzayev](https://github.com/RahimRzayev)

<p>
  <img src="docs/screenshots/gallery.jpg" width="200" alt="Gallery grid with hearts on favourites">
  <img src="docs/screenshots/detail.jpg" width="200" alt="Photo detail with title, author and heart">
  <img src="docs/screenshots/favourites.jpg" width="200" alt="Favourites grid with a row of collections">
  <img src="docs/screenshots/gallery-dark.jpg" width="200" alt="Gallery grid in dark appearance">
</p>

## Features

- Photo grid: square thumbnails, 3 columns on an iPhone and more on wider screens
  - Loads 30 photos per page; the next page is requested ten photos before the end of the list
  - Pull to refresh
  - Loading, empty and error states, each error with its own explanation and a way to retry
  - A small heart marks the thumbnails of favourites
  - Search: type words into the field at the top of the gallery and press Search
    - The photos found open as a grid of their own, with the same pages, pull to refresh, hearts and detail screen
    - Going back shows the feed as it was left; words that find nothing say so
- Photo detail: the picture with its title, author and description
  - Swipe sideways through the photos of the grid; more photos load as the end of the list comes near
  - Going back, the grid shows the photo last looked at, however far the swiping went
  - The picture the grid showed appears at once and is replaced by a sharper one when it has loaded
  - Pinch or double tap the picture to zoom in, and move it about with a finger
  - A heart marks the photo as a favourite. Favourites are stored on the device with Core Data and survive a restart
- Favourites: a grid of every photo marked with a heart, the newest first
  - Remove a favourite by tapping its heart on the detail screen, by long press on its thumbnail, or with the VoiceOver action "Remove from Favourites"
  - Swipe through the favourites on the detail screen; a photo un-hearted there keeps its page until you go back
  - The pictures of favourites are kept on the device, so the favourites can be looked at offline
  - If the database cannot be opened, the screen says so instead of showing an empty list
  - Collections: sort favourites into named groups such as "Nature" or "People"
    - A row of chips above the grid shows "All", every collection and "+"; a tap on a chip shows that collection only
    - Long press a favourite to tick the collections it belongs to, or to make a new one for it; a photo can be in several
    - Long press a chip to rename or delete its collection; the photos stay favourites
    - A photo that stops being a favourite leaves every collection
    - VoiceOver offers the same as actions on each photo and on each chip
- Dynamic Type, VoiceOver labels, light and dark appearance, iPhone and iPad in both orientations

## What makes it different

- **No third-party code.** Networking, the image cache (memory and disk), and storage are written on `URLSession`, `NSCache` and Core Data. Xcode alone builds the project.
- **Favourites work offline, pictures included.** Each favourite is stored as a full copy of the photo's details, and its pictures are moved out of the cache into a folder the system never clears.
- **A schema that already changed once.** Collections arrived as a second version of the Core Data model. A database written by the first version is upgraded when it opens, and a test proves it with a database written by the first model.
- **Search without new screen logic.** A search is wrapped as a feed, so its results are shown by the same grid, view model and detail screen as the main feed.
- **One source of truth for favourites.** A tapped heart shows at once on every screen, saves run in the order of the taps, and a save that fails is undone and explained once.
- **Scrolling stays smooth.** Requests for the same image share one download, a download nobody waits for is cancelled, and images are decoded off the main thread.
- **Paging that survives a growing list.** The detail screen finds photos by id, so photos that arrive while you swipe can be swiped to, and the feed repeating a photo cannot crash the grid.
- **Every failure has its own words.** Offline, a wrong key, the hourly limit and a broken database each get a message that says what to do.
- **286 unit tests**, including the timing rules (overlapping loads, cancelled downloads, saves in order). None of them uses the network.

## Requirements

- Xcode 16 or later (Swift 6 language mode, Swift Testing, project format 77)
- iOS 17.0 or later
- Built and tested with Xcode 27.2 on iOS 27.2 simulators (iPhone and iPad). Older Xcode and iOS versions were not run.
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

- **Coordinators** own navigation. `AppCoordinator` builds the tab bar and starts one coordinator per tab. `GalleryCoordinator` and `FavouritesCoordinator` open the detail screen when their grid reports a tapped photo, and `GalleryCoordinator` opens the results of a search as a second grid; `PhotoDetailScreen` builds it for both.
- **ViewModels** hold screen state and logic and know nothing about UIKit views.
  - `GalleryViewModel` publishes one `GalleryViewState` value (content, end-of-list state, which photos are favourites) through Combine; the view controller draws whatever that value says.
  - The view controller knows it only as the `GalleryViewModeling` protocol.
  - Its inputs are `async` methods, so tests simply `await` them. The view controller owns the tasks and cancels them when it goes away.
  - It drops photos the feed repeats on a later page (a diffable data source crashes on duplicate ids), skips a page made only of repeats, and ignores a page that arrives after a refresh replaced the list. After three pages of repeats in a row it treats the feed as finished, so a feed that only repeats itself cannot use up the request quota.
  - When two loads of the first page overlap, the one started last decides what is shown.
  - A load whose task was cancelled is never shown as an error; the screen goes back to what it showed before.
- **The detail screen** is a `UIPageViewController` with one page per photo.
  - `PhotoPagerViewModel` pages through a `PhotoListSource`: a protocol with the current photos and a publisher of them. The gallery's view model conforms to it, so the pager never learns where the photos come from.
  - Opened from the favourites, it pages through a `PhotoListSnapshot`: the photos of the favourites grid as they were at that moment (every favourite, or the chosen collection). A photo un-hearted on its own page stays there with an empty heart, so the pager never loses the photo it is showing. It can be hearted again on the spot; it then counts as the newest favourite.
  - It finds photos by id, never by a remembered position, because the list grows while it is paged through.
  - The page controller remembers which pages are next to the current one, including "none" at the end of the list. When the list grows, the pager makes it ask again; otherwise photos that arrive later could not be swiped to.
  - Showing a photo near the end asks the grid for its next page. The grid owns that load, so it still arrives when the detail screen has been closed. If that page failed to load, arriving at the last photo tries it once more.
  - Each page has its own `PhotoDetailViewModel` (texts, picture addresses, whether the photo is a favourite).
- **Favourites** are shared through `FavouritesStore`, one object for the whole app.
  - Screens with a heart know it as the `FavouritesStoring` protocol (which ids are favourites, toggle one). The favourites screen knows it as `FavouritesListing` (the photos in order, whether storage could be read, remove one) and as `FavouriteCollectionsManaging` (the collections and the changes to them).
  - It publishes its state with Combine. A heart tapped on one screen shows on every other screen: on the detail page, as a badge in the grid, and in the favourites grid.
  - It tells "not read yet", "read" and "cannot be read" apart, so a broken database is never shown as "no favourites".
  - A tap shows at once and is saved afterwards. If the save fails, the heart goes back and an alert explains.
  - It holds the collections too, under the same rule. Removing a favourite takes it out of its collections in the same step, and a failed save puts both back.
  - The store runs its own saves, one after the other in the order of the taps. Two quick taps cannot reach storage in the wrong order, and a heart tapped just before leaving a screen is still saved.
  - The alert is shown by `AppCoordinator`, not by the screen with the heart: the save can fail after that screen has gone.
  - Which collection is chosen is kept by `FavouritesViewModel`, not by the store: it is a way of looking at the favourites, not data.
  - When nothing is being saved, it hands the image loader the pictures of the favourites that storage holds, to be kept on the device. It does so after every change and one list at a time, so a picture that could not be downloaded gets another try and an older list never arrives after a newer one.
- **Views** are a `UICollectionView` with a compositional layout and a diffable data source keyed by photo id. The column count comes from the available width, not from the device type. The row of collections is the header of the favourites grid, so it scrolls away with the photos.
- **Dependencies** are created once in `AppDependencies` and passed down through the coordinators' initialisers.
- **Services** sit behind protocols, so each one can be replaced in tests.
  - `PhotoService` loads the feed and `PhotoSearchService` finds photos by words. `UnsplashPhotoService` implements both on top of `HTTPClient`, a one-method protocol over `URLSession`.
    - `PhotoSearchFeed` wraps one search as a `PhotoService`. The gallery's view model pages through it like through the feed, so search needed no change to the view model or the detail screen.
    - A search is sent when the person presses Search, not with every letter: the demo key allows 50 requests an hour.
  - API responses are decoded into `UnsplashPhotoDTO` and converted to the app's own `Photo` model, so an API change stays in one file.
  - Failures are mapped to `NetworkError` (`offline`, `unauthorized`, `rateLimited`, …). A cancelled request stays a `CancellationError`, so screens can ignore it.
  - `ImageLoader` turns a URL into an image. `CachedImageLoader` looks in memory, then on disk, then on the network. No third-party image library is used.
    - Requests for one image share a single download; the download is cancelled once every caller waiting for it has cancelled, so cells scrolled off screen stop using the network.
    - An image already in memory is returned synchronously, so reused cells do not flash a placeholder.
    - Images are decoded off the main thread; memory is bounded by decoded size and the disk folder is trimmed least-recently-used first.
    - Through the `ImageKeeping` protocol it also keeps chosen images for good. They move out of the cache folder into Application Support, which the system never clears; an image that is missing is downloaded, sharing a download that is already running for a screen. One that cannot be downloaded now is kept as soon as a screen loads it. The folder is left out of the device backup, because every file in it can be downloaded again.
  - `FavouritesRepository` keeps the photos a person marked as favourites, and `FavouriteCollectionsRepository` the collections they are sorted into. `CoreDataFavouritesRepository` implements both with Core Data.
    - Each favourite is stored as a full copy of the photo's details (texts, sizes, image addresses, author), so the list needs no request to Unsplash. The pictures themselves are not in the database: they are files kept by the image loader (see above).
    - The rest of the app only ever sees `Photo` values; managed objects never leave the repository.
    - All work runs on one background context, so the main thread is never blocked and two changes cannot interleave.
    - A photo's id is unique in the database itself. Adding a favourite again keeps the stored one, with the date it was first added.
    - Collections came later, as a second version of the data model: a `PhotoCollection` row with a unique id, linked many-to-many to the favourites. Core Data upgrades a database of the first version when it opens it.
    - The database itself keeps the two lists in step: deleting a collection keeps its photos, and deleting a favourite takes it out of every collection.
    - The database opens in the background at launch. If it cannot be opened, every call reports the error; the app does not crash.
    - The database file lives in Application Support: the system does not clear it to free space, and it is part of the device backup.

### Decision records

The reasons behind each decision, with the alternatives that lost and the trade-offs, are in [`docs/adr`](docs/adr/README.md):

| | Decision |
|---|---|
| [0001](docs/adr/0001-mvvm-with-coordinators.md) | MVVM with coordinators, protocols between layers |
| [0002](docs/adr/0002-programmatic-uikit-and-collection-views.md) | Programmatic UIKit with a compositional, diffable photo grid |
| [0003](docs/adr/0003-async-await-for-work-combine-for-state.md) | `async/await` for work, Combine for state |
| [0004](docs/adr/0004-no-dependencies-own-image-loader.md) | No third-party dependencies; an own image loader |
| [0005](docs/adr/0005-networking-layer.md) | Networking: `HTTPClient`, DTO mapping and typed errors |
| [0006](docs/adr/0006-core-data-for-favourites.md) | Core Data for favourites, with a full copy of each photo |
| [0007](docs/adr/0007-one-favourites-store.md) | One `FavouritesStore` as the single source of truth |
| [0008](docs/adr/0008-detail-pager-over-a-photo-list.md) | The detail screen as a pager over a list of photos |
| [0009](docs/adr/0009-keeping-favourite-pictures-offline.md) | Pictures of favourites kept outside the cache |
| [0010](docs/adr/0010-swift-6-language-mode.md) | Swift 6 language mode |
| [0011](docs/adr/0011-xcodegen-project.md) | Xcode project generated with XcodeGen, and committed |
| [0012](docs/adr/0012-access-key-in-xcconfig.md) | The access key in a git-ignored xcconfig |
| [0013](docs/adr/0013-testing-approach.md) | Testing with Swift Testing and hand-written stubs |
| [0014](docs/adr/0014-dependencies-through-initialisers.md) | Dependencies created once and passed through initialisers |
| [0015](docs/adr/0015-collections-of-favourites.md) | Collections of favourites, as a second version of the data model |
| [0016](docs/adr/0016-search-as-a-second-gallery.md) | Search results as a second gallery over another list |

### Frameworks

Apple frameworks only: UIKit, Combine, Core Data, Foundation (`URLSession`, Swift concurrency) and CryptoKit (file names of cached images). Tests use Swift Testing. No pods and no Swift packages. Build tools: [XcodeGen](https://github.com/yonaskolb/XcodeGen) for the project file and [SwiftLint](https://github.com/realm/SwiftLint) for style.

### Patterns and principles

| Pattern | Where |
|---|---|
| MVVM | `GalleryViewController` draws the `GalleryViewState` that `GalleryViewModel` publishes; the same pair exists for Favourites and the detail page |
| Coordinator | `AppCoordinator`, `GalleryCoordinator`, `FavouritesCoordinator` build the screens and own every move between them; a screen only reports a tap or a search through a closure |
| Observer | Combine publishers: a view model's `statePublisher`, the store's `favouriteIDsPublisher`, `collectionsPublisher` and `failures` |
| Adapter | `PhotoSearchFeed` gives one search the interface of a feed (`PhotoService`), so the gallery's view model can page through it |
| Delegate | `UICollectionViewDelegate` on both grids; `UISearchBarDelegate` on the gallery; `UIPageViewControllerDataSource` and `UIPageViewControllerDelegate` on `PhotoPagerViewController`; `PhotoZoomView` is its own `UIScrollViewDelegate` |
| Factory | `AppDependencies.live()` builds the real services; `PhotoDetailScreen.make` builds the detail screen for both tabs; `PhotoGridLayout.make` builds the grid layout |
| Repository | `FavouritesRepository` and `FavouriteCollectionsRepository`, both implemented by `CoreDataFavouritesRepository` |
| Data transfer object | `UnsplashPhotoDTO` mirrors the API and is mapped to the app's `Photo`; `UnsplashSearchResultsDTO` mirrors the answer of a search |
| Dependency injection | Services and view models come through initialisers. What a screen reports back (`onSelectPhoto`, `onSearch`) is a closure its coordinator sets |
| Singleton | Deliberately not used for the app's own types. The services are created once in `AppDependencies` and passed down, so tests can replace each one. The only shared instances are the system's own (`URLSession.shared`, `FileManager.default`, `Bundle.main`) |

| Principle | Example |
|---|---|
| Encapsulation | State is `private` or `private(set)`; `FavouritesStore` alone changes the favourites and their collections, and Core Data objects never leave `CoreDataFavouritesRepository` |
| Abstraction | View models and views see protocols (`PhotoService`, `ImageLoader`, `FavouritesStoring`), not `URLSession` or Core Data |
| Polymorphism | `PhotoService` is `UnsplashPhotoService`, `MissingAccessKeyPhotoService` or a `PhotoSearchFeed`; `PhotoListSource` is the live gallery list or a fixed `PhotoListSnapshot` |
| Inheritance | Used only where UIKit and Core Data ask for it (`UIViewController`, `UICollectionViewCell`, `UIButton`, `NSManagedObject`) and between protocols (`TabCoordinator: Coordinator`). Behaviour is shared by composition |
| Single responsibility | `UnsplashPhotoService` builds requests and checks answers, `UnsplashPhotoDTO` knows the JSON, `ErrorMessage` knows the words |
| Open/closed | The pager works with any `PhotoListSource`; Favourites gave it a new list without a change to the pager. Search gave `GalleryViewModel` a new `PhotoService` without a change to the view model |
| Liskov substitution | Every stub in the tests stands in for the real service through the same protocol, and `PhotoListSnapshot` replaces the live list |
| Interface segregation | `FavouritesStore` is seen as `FavouritesStoring` by screens with a heart, and as `FavouritesListing` and `FavouriteCollectionsManaging` by the favourites screen; `ImageLoader` and `ImageKeeping` are two protocols on one loader |
| Dependency inversion | View models depend on service protocols; the concrete services are chosen in one place, `AppDependencies.live()` |

## Tests and lint

- `GalleryTests` holds 286 unit tests written with Swift Testing. Run them with **Product → Test** (⌘U).
- Every service sits behind a protocol with a hand-written stub, so view models, coordinators, the store and the image loader are tested without the network. The disk cache and the Core Data repository are tested on real temporary files.
- A migration test writes a database with the first version of the data model and opens it with the current one.
- The in-memory repository the other tests use passes the same rule tests as the Core Data one, so tests built on it say something about the app.
- SwiftLint runs as a build step with the rules in `.swiftlint.yml`.

## Assumptions and extras

**Assumptions**

- "Title" is the photo's `alt_description` with a capital first letter, because Unsplash photos have no title field. "Description" is the `description` field and is hidden when it is empty. The author is shown as "by <name>".
- "A list of curated photos" is the List Photos endpoint (`/photos`), 30 per page. Search uses the Search Photos endpoint (`/search/photos`), also 30 per page. Sponsored photos in the feed are shown like any other photo.
- The favourites are a grid, newest first (the brief allows a list or a grid).
- A favourite is removed by tapping its heart on the detail screen, or by long press on its thumbnail. There is no confirmation, because the photo can be hearted again.
- English only. iPhone and iPad, portrait and landscape.
- The Unsplash demo key allows 50 requests per hour. When the limit is reached the app says so and offers to try again.

**Beyond the brief**

- Pull to refresh, and loading, empty and error states with a way to retry.
- Offline favourites: details from the database, pictures kept on the device.
- An own image loader with memory and disk caches, shared downloads and cancellation.
- The picture the grid showed appears on the detail screen at once, then the sharper one replaces it.
- The grid returns to the photo last looked at on the detail screen.
- VoiceOver labels, actions for "Remove from Favourites" and for collections, Dynamic Type, dark appearance, iPad layout with more columns.
- A fresh clone builds and runs without a key and explains what is missing.
- Pinch and double-tap zoom on the detail screen.
- Collections of favourites, with a migration of the database.
- Search by words, with its results in a gallery of their own.
- An app icon drawn for the app, with a variant for dark home screens.
- Architecture decision records in `docs/adr`.

**Known limits**

- Search shows no suggestions and no results while typing, and a new search starts from the feed.
- Collections cannot be reordered, a photo is added to them one at a time, and the chosen collection is not remembered after a restart.
- Zoomed in, the picture is still the 1080-pixel version, so it shows no finer detail than that.
- A page that fails to load while swiping on the detail screen has no message there; the swipe stops at the last photo and the grid shows the error on return.
- If the database cannot be opened, the app must be closed and opened again to retry.
- A picture of a favourite that could not be downloaded is fetched again when a screen shows it, when the favourites change, or at the next launch; there is no background retry.

## Project structure

```
Gallery/
  App/          App entry point, scene lifecycle, root coordinator, dependencies
  Core/         Code shared between features: models, networking, photo service, image loading, favourites storage, error messages, configuration
  Features/     One folder per screen flow
  Resources/    Assets and Info.plist
GalleryTests/   Unit tests (Swift Testing)
Config/         Build configuration and secrets template
docs/adr/       Architecture decision records
docs/screenshots/
project.yml     XcodeGen definition of the Xcode project
```

## Screenshots

| Gallery | Photo detail | Favourites | Long press on a favourite |
|---|---|---|---|
| <img src="docs/screenshots/gallery.jpg" width="200" alt="Gallery grid"> | <img src="docs/screenshots/detail.jpg" width="200" alt="Photo detail"> | <img src="docs/screenshots/favourites.jpg" width="200" alt="Favourites grid"> | <img src="docs/screenshots/favourites-remove.jpg" width="200" alt="Long press menu with Collections and Remove from Favourites"> |

| Dark appearance | No favourites yet | Large text | Landscape |
|---|---|---|---|
| <img src="docs/screenshots/gallery-dark.jpg" width="200" alt="Gallery grid in dark appearance"> | <img src="docs/screenshots/favourites-empty.jpg" width="200" alt="Empty favourites screen"> | <img src="docs/screenshots/detail-large-text.jpg" width="200" alt="Photo detail with large accessibility text"> | <img src="docs/screenshots/detail-landscape.jpg" width="360" alt="Photo detail in landscape"> |

| A collection | Collections of a photo |
|---|---|
| <img src="docs/screenshots/favourites-collection.jpg" width="200" alt="Favourites showing only the Nature collection"> | <img src="docs/screenshots/favourites-collections-menu.jpg" width="200" alt="Menu of a photo listing its collections and New Collection"> |

| Search results | Nothing found |
|---|---|
| <img src="docs/screenshots/search-results.jpg" width="200" alt="Grid of the photos found for the word forest"> | <img src="docs/screenshots/search-no-results.jpg" width="200" alt="A search that found nothing, with the words that were searched for"> |

| iPad |
|---|
| <img src="docs/screenshots/ipad-gallery.jpg" width="520" alt="Gallery grid on an iPad with six columns"> |

## Git workflow

- Gitflow: `main` holds the final submission, `develop` is the integration branch, each feature lives on `feature/<name>` and is merged through a pull request.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/), written in the past tense: `feat(gallery): added pagination`.
