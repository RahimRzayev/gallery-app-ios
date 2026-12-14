# 0005. Networking: HTTPClient, DTO mapping and typed errors

Status: Accepted

## Context
The feed comes from the Unsplash "List Photos" endpoint, 30 photos per page as the brief asks. A demo key allows 50 requests per hour, so tests must not use the network. Each failure needs its own message, and a request cancelled because the person left a screen must not show an error.

## Decision
- `HTTPClient` is a one-method protocol: a request in, bytes and an `HTTPURLResponse` out. `URLSessionHTTPClient` implements it with `URLSession`.
- `UnsplashPhotoService` builds the request (`page`, `per_page` of 30, the `Client-ID` header, `Accept-Version: v1`) and checks the status. Search, added later, goes through the same request and checks ([0016](0016-search-as-a-second-gallery.md)).
- The JSON is decoded into `UnsplashPhotoDTO`, which mirrors the API, and mapped to the app's own `Photo` in `toPhoto()`. Blank texts become `nil`.
- Failures become a `NetworkError`: `offline`, `transport`, `unauthorized`, `rateLimited`, `unexpectedStatus` or `decodingFailed`. A 403 counts as `rateLimited` when its header or text says so.
- `NetworkError.translating(_:)` keeps cancellation as `CancellationError`. A view model checks `Task.isCancelled` and shows nothing for a cancelled load.
- `ErrorMessage(error:)` turns each case into a title, a detail and a symbol.

## Alternatives considered
- Decoding straight into `Photo`: an API change would spread into storage and screens.
- Passing `URLError` on as it is: every screen would need to understand system error codes.

## What it improves
- Code quality: tests answer requests with `HTTPClientStub`, offline and without timing.
- Maintainability: an API change stays in `UnsplashPhotoDTO`.
- Scalability: a second endpoint reuses `translatedData(for:)` and the same error type.

## Trade-offs
- Two photo types and a mapping function to keep in step.
- Rate limit detection depends on Unsplash's header and message text.

## Where to look
- `Gallery/Core/Networking/HTTPClient.swift`: the protocol and `translatedData(for:)`.
- `Gallery/Core/Networking/NetworkError.swift`: the cases and `translating(_:)`.
- `Gallery/Core/Photos/UnsplashPhotoService.swift`: the request and status checks.
- `Gallery/Core/Photos/UnsplashPhotoDTO.swift`: the API shape and `toPhoto()`.
- `Gallery/Core/Presentation/ErrorMessage.swift`: one message per error.
- `GalleryTests/Networking/UnsplashPhotoServiceTests.swift`: parsing and error tests.
