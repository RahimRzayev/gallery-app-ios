# 0002. Programmatic UIKit with a compositional, diffable photo grid

Status: Accepted

## Context
The brief asks for UIKit on iOS 17 and later. Both tabs show a photo grid on iPhone and iPad, in both orientations. The gallery list grows page by page while it is on screen.

## Decision
- Every screen is built in code. There is no storyboard and no XIB; the window is created in `SceneDelegate`.
- The grids are a `UICollectionView` with a compositional layout and a `UICollectionViewDiffableDataSource` keyed by `Photo.ID`. The photo itself is looked up when a cell is configured.
- The column count comes from the width the grid really has: at least 3, and one more for every 130 points. Cells are square with 2 point gaps.
- `PhotoGridLayout` and `PhotoCell` are shared by the gallery and the favourites grid. The footer for paging is optional (`hasFooter`).
- Empty, loading and error states use `contentUnavailableConfiguration`.

## Alternatives considered
- Storyboards: hard to review in a diff and easy to break with merge conflicts.
- A flow layout with a manual data source: needs hand-written insert and reload calls, which go wrong when the list changes during a load.
- Columns by device type or orientation: wrong in split view and on a resized iPad window.

## What it improves
- Code quality: the grid applies a snapshot of ids, so UIKit works out the inserts and moves.
- Maintainability: one layout and one cell serve two screens.
- Scalability: a new grid screen reuses `PhotoGridLayout.make(hasFooter:)` and `PhotoCell`.

## Trade-offs
- Layout code has no visual preview.
- A diffable data source crashes on a repeated id, and the feed can repeat a photo on a later page, so `GalleryViewModel` drops repeats.

## Where to look
- `Gallery/Core/Presentation/PhotoGrid/PhotoGridLayout.swift`: `columnCount(forWidth:)` and the layout.
- `Gallery/Core/Presentation/PhotoGrid/PhotoCell.swift`: the shared cell and its heart badge.
- `Gallery/Features/Gallery/GalleryViewController.swift`: `makeDataSource()`, `showPhotos(withIDs:)`, `redrawHearts(ofPhotosWithIDs:)`.
- `Gallery/Features/Favourites/FavouritesViewController.swift`: the same grid without a footer.
- `Gallery/App/SceneDelegate.swift`: the window made in code.
