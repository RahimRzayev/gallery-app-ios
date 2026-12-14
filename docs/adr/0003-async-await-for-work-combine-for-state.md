# 0003. async/await for work, Combine for state and change events

Status: Accepted

## Context
The app loads pages, images and favourites, and the screens must follow changes that start elsewhere: a heart tapped on one screen shows on the others. The brief allows Combine or RxSwift. Tests must be able to wait for a result without sleeps.

## Decision
- Network, image and storage work is `async/await`. View model inputs are `async` methods such as `loadFirstPage()` and `toggleFavourite()`.
- The view controller owns the `Task` that calls an input. `GalleryViewController` keeps its tasks and cancels them in `deinit`.
- Combine carries state and change events: a view model's state to its view (`statePublisher`), the favourites from `FavouritesStore` to the view models, a photo list to the pager (`photosPublisher`), and one-off events such as `failures`, `refreshFailures` and `neighboursChanged`.
- Each grid is drawn from one state value: `GalleryViewState` and `FavouritesViewState`. A detail page has fixed `PhotoDetailContent` and one live value, `isFavouritePublisher`.

## Alternatives considered
- Combine for the work too: chains of operators are harder to read than a plain `await`, and cancellation is less direct.
- RxSwift: allowed, but it is a third-party dependency (see 0004).
- Several published properties per screen: the view could draw one without the other, for example a longer list with the old footer.

## What it improves
- Code quality: a test calls `await viewModel.loadFirstPage()` and then reads `state`.
- Maintainability: a view controller has one `render` method and no rules of its own.
- Scalability: a new screen that follows favourites subscribes to a publisher it already has.

## Trade-offs
- Two concurrency tools to learn instead of one.
- `@Published` announces a new value just before the object holds it, so `PhotoPagerViewModel` keeps its own copy of the list.

## Where to look
- `Gallery/Features/Gallery/GalleryViewState.swift`: the whole screen as one value.
- `Gallery/Features/Gallery/GalleryViewModel.swift`: `async` inputs and `@Published state`.
- `Gallery/Features/Gallery/GalleryViewController.swift`: `bindViewModel()` and `startLoad(_:)`.
- `Gallery/Features/Favourites/FavouritesViewModel.swift`: two store publishers combined into one state.
- `Gallery/Features/PhotoDetail/PhotoPagerViewModel.swift`: the copy of the list.
