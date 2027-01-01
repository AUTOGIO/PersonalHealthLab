# AGENTS.md

Personal Health Lab is a single-Mac SwiftUI app. Swift 6 language mode, strict concurrency, `@Observable`, UI on `@MainActor`. Do not add `@unchecked Sendable` or `nonisolated(unsafe)` without a written reason in the code.

Apple frameworks only. No Swift packages. No network code.

Log with `os.Logger`. Subsystem `local.healthlab.PersonalHealthLab`. Category is the feature name. Do not use `print`.

Never edit `PersonalHealthLab.xcodeproj/project.xcproj` or a `project.pbxproj`. Add Swift files under `PersonalHealthLab/`, `PersonalHealthLabTests/`, or `PersonalHealthLabUITests/` so the synchronized folders pick them up. If a change seems to need a project-file edit, stop and ask.

Do not change signing, entitlements, or the App Sandbox (`ENABLE_APP_SANDBOX=YES`, user-selected files read-only).

New tests use Swift Testing (`import Testing`, `@Test`, `#expect`).

Never diagnose or give medical advice. Metric text stays descriptive. No diagnostic thresholds and no clinical reference ranges unless a later phase explicitly adds them.

Never open, read, parse, copy, or quote real exports under `/Users/mac_mini/Desktop/personal_health_data/`. Tests and fixtures stay synthetic. No real health values in code, tests, fixtures, docs, or commit messages.

## Build

```
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' build
```

## Test

```
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' -only-testing:PersonalHealthLabTests test
```

## AI log

Read `AI-LOG.md` before editing anything in this project, and append an entry to it when you finish: date, AI name, what you did, files changed, what you verified, next/parked items, and do-not-touch notes. Never put health values, raw health data, metrics, secrets, or credentials in `AI-LOG.md`.
