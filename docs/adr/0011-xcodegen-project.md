# 0011. Xcode project generated with XcodeGen, and committed

Status: Accepted

## Context
An `.xcodeproj` file is long, machine-written and hard to review; two branches that add files often conflict in it. Reviewers of this project should still be able to open it with Xcode alone. Build settings, the SwiftLint step and the test scheme's environment need to be readable.

## Decision
- `project.yml` describes the project: the app and test targets, iOS 17.0, Swift 6, the Info.plist values, the SwiftLint build step and the test scheme with `GALLERY_HOSTS_UNIT_TESTS`.
- `xcodegen generate` writes `Gallery.xcodeproj` from it.
- The generated project is committed, so cloning and opening it in Xcode is enough to build and run.
- Shared build settings come from `Config/Base.xcconfig` (see 0012).

## Alternatives considered
- A hand-edited `.xcodeproj` only: settings are spread across a long file and merge conflicts are common.
- Generating the project without committing it: every reviewer would have to install XcodeGen first.
- Tuist or a Swift package as the app's project: more tooling than one app with one test target needs.

## What it improves
- Code quality: build settings sit in one short file that reads like documentation.
- Maintainability: project changes show up as small diffs in `project.yml`.
- Scalability: a new target or scheme is a few lines of YAML.

## Trade-offs
- XcodeGen is needed whenever a file is added or the structure changes, not for everyday edits.
- The committed project can drift from `project.yml` if someone edits it in Xcode and forgets to regenerate.
- The SwiftLint step needs `ENABLE_USER_SCRIPT_SANDBOXING: NO`, because it reads sources outside its declared inputs.

## Where to look
- `project.yml`: targets, settings and the test scheme.
- `Gallery.xcodeproj/project.pbxproj`: the generated output.
- `Config/Base.xcconfig`: the shared build settings file.
- `.swiftlint.yml`: the lint rules the build step runs.
- `README.md`: the "Running" section.
