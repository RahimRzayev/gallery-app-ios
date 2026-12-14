# 0013. Testing with Swift Testing and hand-written stubs

Status: Accepted

## Context
The brief asks for unit tests. Many rules depend on timing: overlapping loads, cancelled downloads, saves in order. A demo key allows 50 requests per hour, so tests must never use the network, yet they run inside the app.

## Decision
- Tests use Swift Testing: `@Suite`, `@Test` with a sentence as its name, and `#expect` / `#require`.
- The services the screens use are protocols, each with a hand-written test double: `HTTPClientStub`, `PhotoServiceStub`, `ImageLoaderStub`, `ImageKeeperSpy` and `InMemoryFavouritesRepository`. `RootWindow` lets `WindowSpy` stand in for the window.
- Stubs can hold a call until the test releases it, so "while it is loading" is a state the test controls, not a sleep.
- `DiskImageStore` and `CoreDataFavouritesRepository` are tested for real, each test on its own temporary folder or database file.
- The test scheme sets `GALLERY_HOSTS_UNIT_TESTS`. `SceneDelegate` reads it through `LaunchEnvironment` and keeps the screens off, and a test checks that the flag is set.
- A test that waits for a task the code started carries `.timeLimit(.minutes(1))`, and the waiting helpers stop when the test is cancelled.

## Alternatives considered
- XCTest: works, but expectations and `XCTAssert` calls are longer than `#expect`.
- A mocking library: a dependency, and hand-written stubs read as plain code.
- Tests against the real API: slow, flaky, and they spend the hourly quota.

## What it improves
- Code quality: tricky timing rules have tests that fail before the fix.
- Maintainability: test names describe behaviour in plain sentences.
- Scalability: a new service gets one more stub of the same shape.

## Trade-offs
- Each stub is code to keep in step with its protocol.
- A waiting test that hangs takes up to its one-minute limit to fail.

## Where to look
- `GalleryTests/TestSupport.swift`: `waitUntil` and its time limit note.
- `GalleryTests/Networking/HTTPClientStub.swift`: a stub that holds responses.
- `GalleryTests/Favourites/FavouritesStoreTests.swift`: ordering and undo tests.
- `Gallery/App/LaunchEnvironment.swift` and `GalleryTests/App/LaunchEnvironmentTests.swift`: the test host flag.
- `project.yml`: the test scheme's environment variable.
