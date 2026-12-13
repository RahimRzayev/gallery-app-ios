# Gallery

An iOS image gallery app that browses photos from the [Unsplash API](https://unsplash.com/developers) and lets you mark favourites, which are stored on the device.

Author: [Rahim Rzayev](https://github.com/RahimRzayev)

> Work in progress. Sections marked _coming_ are filled in as each feature is merged.

## Features

- Photo grid with pagination — _coming_
- Photo detail with title, description and swipe between photos — _coming_
- Favourites stored locally with CoreData — _coming_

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

The key is copied into the app bundle at build time. That is fine for a demo key; a production app would keep the key on a server and proxy the requests.

## Running

1. Open `Gallery.xcodeproj` in Xcode.
2. Select the `Gallery` scheme and an iOS 17+ simulator.
3. Press **Run** (⌘R). Press **Test** (⌘U) to run the unit tests.

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) and committed, so XcodeGen is only needed when the project structure changes:

```sh
xcodegen generate
```

## Architecture

MVVM + Coordinator, built with programmatic UIKit.

- **Coordinators** own navigation. `AppCoordinator` builds the tab bar and starts one coordinator per tab.
- **ViewModels** hold screen state and logic — _coming_
- **Services** sit behind protocols, so each one can be replaced in tests.
  - `PhotoService` loads the feed. `UnsplashPhotoService` implements it on top of `HTTPClient`, a one-method protocol over `URLSession`.
  - API responses are decoded into `UnsplashPhotoDTO` and converted to the app's own `Photo` model, so an API change stays in one file.
  - Failures are mapped to `NetworkError` (`offline`, `unauthorized`, `rateLimited`, …). A cancelled request stays a `CancellationError`, so screens can ignore it.
  - `ImageLoader` turns a URL into an image. `CachedImageLoader` looks in memory, then on disk, then on the network. No third-party image library is used.
    - Requests for one image share a single download; the download is cancelled once every caller waiting for it has cancelled, so cells scrolled off screen stop using the network.
    - An image already in memory is returned synchronously, so reused cells do not flash a placeholder.
    - Images are decoded off the main thread; memory is bounded by decoded size and the disk folder is trimmed least-recently-used first.
  - Favourites storage — _coming_

A fuller overview and the reasons behind each decision — _coming_

## Assumptions and extras

_Coming: assumptions made and features added beyond the brief._

## Project structure

```
Gallery/
  App/          App entry point, scene lifecycle, root coordinator
  Core/         Code shared between features: models, networking, photo service, image loading, configuration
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
