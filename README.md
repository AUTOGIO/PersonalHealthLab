# Personal Health Lab

Local macOS app for exploring one person's health data on this Mac. Phase 1 is the app shell, the SwiftData schema, the metric catalog, and synthetic demo charts. It does not diagnose or give medical advice.

The Xcode project is `PersonalHealthLab.xcodeproj` (Xcode 27 `project.xcproj`). Targets are macOS only, Swift 6. There are no Swift packages and no network code.

## Build

```
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' build
```

## Test

```
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' -only-testing:PersonalHealthLabTests test
```

Tests use synthetic fixtures only. Do not point the app at a real Apple Health export in this phase.
