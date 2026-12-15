# Architecture decision records

These records explain the main decisions behind the Gallery app. Each one states the problem, what was chosen, what else was considered and why it lost, what the choice improves, and what it costs. They describe the code as it is; where a later change replaced an earlier approach, the record says so. Each record ends with the files to open to see the decision in the code.

| No. | Decision | Summary |
|---|---|---|
| [0001](0001-mvvm-with-coordinators.md) | MVVM with coordinators | View models hold state and rules, coordinators own navigation, and layers talk through protocols. |
| [0002](0002-programmatic-uikit-and-collection-views.md) | Programmatic UIKit and the photo grid | Screens built in code; one compositional, diffable grid keyed by photo id, with columns from the width. |
| [0003](0003-async-await-for-work-combine-for-state.md) | async/await and Combine | `async/await` does the work; Combine publishes state and change events; each grid draws one state value. |
| [0004](0004-no-dependencies-own-image-loader.md) | No dependencies, own image loader | An actor with a memory and a disk cache, shared downloads, cancellation and decoding off the main thread. |
| [0005](0005-networking-layer.md) | Networking layer | `HTTPClient` over `URLSession`, a DTO mapped to `Photo`, typed `NetworkError`, cancellation kept apart. |
| [0006](0006-core-data-for-favourites.md) | Core Data for favourites | A full copy of each photo on one background context, with the id unique in the store. |
| [0007](0007-one-favourites-store.md) | One favourites store | One object shows changes at once, saves them in order, undoes failures and has three read states. |
| [0008](0008-detail-pager-over-a-photo-list.md) | Detail pager | A `UIPageViewController` over a `PhotoListSource`, photos found by id, a fixed list from Favourites. |
| [0009](0009-keeping-favourite-pictures-offline.md) | Offline pictures of favourites | Pictures of favourites move out of the cache into Application Support through `ImageKeeping`. |
| [0010](0010-swift-6-language-mode.md) | Swift 6 language mode | Data-race checks as errors; main-actor UI, actors for images, `Sendable` models, two explained exceptions. |
| [0011](0011-xcodegen-project.md) | XcodeGen project | The project is generated from `project.yml` and the result is committed. |
| [0012](0012-access-key-in-xcconfig.md) | Access key in an xcconfig | The key lives in a git-ignored file; without one the app builds and explains what is missing. |
| [0013](0013-testing-approach.md) | Testing approach | Swift Testing, hand-written stubs, no network, screens off while hosting tests, time limits on waiting tests. |
| [0014](0014-dependencies-through-initialisers.md) | Dependencies through initialisers | Services built once in `AppDependencies` and passed down; no singletons of the app's own. |
| [0015](0015-collections-of-favourites.md) | Collections of favourites | A second data model version adds named collections; the store keeps them in step like the favourites. |
| [0016](0016-search-as-a-second-gallery.md) | Search as a second gallery | A search is wrapped as a feed, so its results get a gallery screen of their own with nothing new in the view model. |
