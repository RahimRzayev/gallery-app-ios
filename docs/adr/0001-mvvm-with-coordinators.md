# 0001. MVVM with coordinators, protocols between layers

Status: Accepted

## Context
The brief rules out MVC and MVP. Two tabs open the same detail screen, each over its own list. Screen logic must be testable without views, and screens must not know about each other.

## Decision
- **View models** hold a screen's state and rules. They are `@MainActor` classes and import no UIKit views.
- **View controllers** draw what the view model publishes and report what the person does. Each one sees its view model through a protocol, for example `GalleryViewModeling`.
- **Coordinators** own navigation. `AppCoordinator` builds the tab bar and starts one `TabCoordinator` per tab. A grid reports a tapped photo id, or the words of a search, through a closure; its coordinator decides what opens.
- **Services** (network, images, storage) sit behind protocols.

## Alternatives considered
- MVC: banned by the brief, and it puts the rules inside view controllers where tests cannot easily reach them.
- MVVM without coordinators: view controllers would push each other, so the detail screen could not be reused by both tabs without each grid knowing about it.

## What it improves
- Code quality: every rule sits in a view model that a test can drive with plain `await` calls.
- Maintainability: a screen can be moved or reused by changing one coordinator.
- Scalability: a new tab is one more `TabCoordinator` in the list `AppCoordinator` starts.

## Trade-offs
- More files: a screen is a view controller, a view model, a protocol and a state type.
- Images are loaded by the views themselves (`PhotoCell`, `PhotoDetailViewController`) through `ImageLoader`, not through a view model. It keeps cells simple, but it is a step outside strict MVVM.
- Coordinators know concrete types: `FavouritesCoordinator` reads `FavouritesViewModel.photos` to build the detail list.

## Where to look
- `Gallery/Core/Coordinator/Coordinator.swift`: the `Coordinator` and `TabCoordinator` protocols.
- `Gallery/App/AppCoordinator.swift`: the tab bar and the tab coordinators.
- `Gallery/Features/Gallery/GalleryCoordinator.swift`: builds the grid and opens the detail screen.
- `Gallery/Features/Gallery/GalleryViewModeling.swift`: what the grid needs from its view model.
- `Gallery/Features/Gallery/GalleryViewController.swift`: `render(_:)` draws one state value.
