# 0016. Search results as a second gallery over another list

Status: Accepted

## Context
The feed shows what Unsplash chose. To find a photo of something, a person needs to search by words. The gallery already has everything a list of results needs: pages, pull to refresh, the states for loading, nothing and failure, hearts, and the detail screen. The demo key allows 50 requests an hour, and every search is one of them.

## Decision
- `PhotoSearchService` is a second small protocol: one page of the photos that match some words. `UnsplashPhotoService` implements it with the "Search Photos" endpoint and shares the request, the checks and the errors with the feed.
- `PhotoSearchFeed` wraps one search as a `PhotoService`. `GalleryViewModel` pages through it without knowing that it is a search.
- A search says how many pages it has. `PhotoSearchFeed` remembers that and answers the page after the last one itself, with an empty page. The view model learns that a list ended from an empty page, so the end of a search costs no request.
- The results are a second `GalleryViewController`, pushed on top of the feed by `GalleryCoordinator`. It differs from the feed in three things: its title is the words, it has no search field, and its empty state says that nothing was found.
- The feed keeps its list while the results are open. Going back costs no request.
- A search starts when the person presses "Search", not with every letter.
- The search field stays in sight. By default it hides until the list is pulled down. Held in place, it makes the bar open with a small title, so the feed sizes the bar once when it first appears.
- A "+" in the words is sent as `%2B`. `URLComponents` leaves it bare, and a server reads a bare "+" in a query as a space.
- The search answer has its own type, `UnsplashSearchResultsDTO`: the photos sit inside an object, next to the number of pages. Its shape was read off a real answer and is pinned by a fixture.

## Alternatives considered
- A search mode inside `GalleryViewModel`: two lists, two page counters and a switch between them in the type that already has the hardest timing rules of the app.
- Results drawn over the feed by `UISearchController`: a second place that shows a grid, with its own way into the detail screen.
- Searching while typing, with a delay: several requests per search out of 50 an hour.
- A `search` method on `PhotoService`: every screen and stub that only needs the feed would have to know about search.

## What it improves
- Code quality: no change to `GalleryViewModel` or to the pager; the new code is a protocol, a small adapter and one coordinator method.
- Maintainability: a fix to paging, refreshing or the states reaches the feed and the results at once.
- Scalability: another list of photos (a topic, a user's photos) is one more `PhotoService` handed to the same screen.

## Trade-offs
- No suggestions and no results while typing.
- A new search needs a step back to the feed first; the results screen has no search field of its own.
- The number of results is not shown.
- `PhotoSearchFeed` is an actor because it remembers the number of pages; the plain feed needs no state.

## Where to look
- `Gallery/Core/Photos/PhotoSearchService.swift` and `PhotoSearchFeed.swift`: the protocol and the adapter.
- `Gallery/Core/Photos/UnsplashPhotoService.swift`: `searchPhotos(matching:page:)` and the shared `send`.
- `Gallery/Core/Photos/UnsplashSearchResultsDTO.swift`: the shape of the answer.
- `Gallery/Features/Gallery/GalleryCoordinator.swift`: `showSearchResults(for:openedFrom:)`.
- `Gallery/Features/Gallery/GalleryViewController.swift`: `Kind`, the search field, the empty state of a search.
- `GalleryTests/Networking/UnsplashPhotoServiceTests.swift`, `PhotoSearchFeedTests.swift`, `GalleryTests/Gallery/GalleryCoordinatorTests.swift`.
