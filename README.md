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

## Interactive terminal

The default Overview displays a private dashboard snapshot in the app's Application Support directory. The toolbar's local snapshot toggle switches back to the original SwiftData overview. The snapshot is separate from the SwiftData import screen.

Choose **Connect personal_health_data folder…** in the status menu and select the parent of the Apple Health export folders. The app reads only export.xml and electrocardiograms/*.csv inside apple_health_export_* directories. It watches while the app is open, checks again on launch, and remembers a read-only security-scoped bookmark when macOS permits. **Disconnect folder** removes that bookmark. The last snapshot remains available. **Refresh now** forces a rescan. If an export fails to parse, the app keeps the previous snapshot.

Export snapshots use source name, timestamps, type, original value, and unit for deduplication. The parser expects the units and 512 Hz ECG format of the supplied exports. Most points are daily sample means. Exercise is summed. Overlapping asleep intervals are merged by local noon-to-noon sleep day. Correlations require at least three shared dates and nonzero variation. CPAP and laboratory screens are generated examples only and are excluded from these correlations.

The Metal surface is a smoothed inverse-distance estimate in normalized coordinates. It can extrapolate beyond observed points. Use Points to see the input samples without the estimated grid. The 3D Explorer supports changing axes, rotation, zoom, wireframe, and reset. The activity map uses a separate color range per row.

For launch testing, PHL_WORKSPACE selects an initial workspace by its Workspace raw value. The dashboard integration UI test expects a local snapshot. Keep all health snapshots, test results, and personal screenshots out of source control.

## User guide

[Read the guide](USER_GUIDE.md) · [Offline printable edition](Documentation/USER_GUIDE.html) · [Synthetic practice file](Documentation/FAKE_Watch_6_records.xml)
