# 0008. Detail screen as a pager over a PhotoListSource

Status: Accepted

## Context
A sideways swipe on the detail screen moves through the list the person came from. From the gallery that list grows while it is paged through; from Favourites a photo can be un-hearted on its own page.

## Decision
- The detail screen is a `UIPageViewController` with one `PhotoDetailViewController` per photo. `PhotoDetailScreen.make` builds it for both tabs.
- `PhotoPagerViewModel` pages over a `PhotoListSource`: the photos now and a publisher of them. `GalleryViewModel` conforms to it.
- Photos are found by id, never by a remembered position.
- When the list changes, the page controller is made to ask again for the neighbours, once any running swipe has ended.
- The pager only reports which position is on screen. The gallery screen owns the load of its next page, so it still arrives after the detail screen has closed.
- The grid behind is told which photo is on screen. When it appears again it scrolls to that photo if the photo is out of view, so the person comes back to the photo they last looked at. It scrolls on return and not while covered, because its size can change meanwhile. The photo that was tapped is left where it was tapped (`PhotoGridReturnPoint`).
- From Favourites, the pager pages over a `PhotoListSnapshot`, the favourites as they were when it opened. An un-hearted photo keeps its page with an empty heart.

## Alternatives considered
- A horizontal collection view: needs its own page building and rotation handling.
- Paging over the live favourites list: the open photo vanished from under the pager. The snapshot replaced it.

## What it improves
- Code quality: the pager does not know where its photos come from.
- Maintainability: one builder and one pager serve both tabs.
- Scalability: any new list can be paged by conforming to `PhotoListSource`.

## Trade-offs
- The detail screen has no place to show a failed page; arriving at the last photo retries it instead.
- "A swipe is running" is a flag, which replaced a count. A list that grows between two overlapping swipes can make the second swipe snap back once.

## Where to look
- `Gallery/Core/Photos/PhotoListSource.swift` and `Gallery/Core/Photos/PhotoListSnapshot.swift`: the list protocol and the fixed list.
- `Gallery/Features/PhotoDetail/PhotoPagerViewModel.swift`: neighbours by id.
- `Gallery/Features/PhotoDetail/PhotoPagerViewController.swift`: `refreshNeighbours()` and `isSwiping`.
- `Gallery/Features/PhotoDetail/PhotoDetailScreen.swift`: the shared builder.
- `Gallery/Features/Gallery/GalleryCoordinator.swift`: the gallery owns the next page and follows the photo shown.
- `Gallery/Core/Presentation/PhotoGrid/PhotoGridReturnPoint.swift`: where the grid is on return.
