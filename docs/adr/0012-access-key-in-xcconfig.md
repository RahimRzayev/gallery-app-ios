# 0012. The Unsplash access key in a git-ignored xcconfig

Status: Accepted

## Context
Every Unsplash request needs an access key. The key must never reach the repository. A fresh clone should still build, run its tests and tell the person what is missing, instead of crashing.

## Decision
- `Config/Base.xcconfig` sets `UNSPLASH_ACCESS_KEY` to empty, then includes `Secrets.xcconfig` with `#include?`, which skips a file that does not exist.
- `Config/Secrets.xcconfig` holds the real key and is listed in `.gitignore`. `Config/Secrets.example.xcconfig` is committed as the template.
- `project.yml` copies the value into Info.plist as `UnsplashAccessKey`. `AppConfiguration` reads it and throws `missingValue` when it is empty.
- With no key, `AppDependencies` uses `MissingAccessKeyPhotoService`, which fails as `unauthorized` without sending a request. The gallery shows "Check your Unsplash access key" and where to put one.
- A key that Unsplash rejects gets the same message from its 401 answer.

## Alternatives considered
- A key in a Swift source file: easy to commit by mistake.
- An environment variable in the scheme: the scheme is committed, and the key would not reach a build installed without Xcode.

## What it improves
- Code quality: the key is read and checked in one place, `AppConfiguration`.
- Maintainability: changing the key is a one-line edit with no code change.
- Scalability: other build-time values can follow the same path.

## Trade-offs
- The key is copied into the app bundle, where it can be read. That is fine for a demo key; a production app would keep it on a server and proxy the requests.
- If the example placeholder is copied but not replaced, a request is still sent and fails with 401.

## Where to look
- `Config/Base.xcconfig`: the empty default and `#include?`.
- `Config/Secrets.example.xcconfig`: the template.
- `.gitignore`: the ignored secrets file.
- `Gallery/Core/Configuration/AppConfiguration.swift`: reading and checking the key.
- `Gallery/App/AppDependencies.swift`: `makePhotoService(accessKey:httpClient:)` and `MissingAccessKeyPhotoService`.
- `GalleryTests/App/AppDependenciesTests.swift`: no key, no request.
