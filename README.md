# Personal Health Lab

Local macOS app for exploring one person's health data on this Mac. It imports Apple Health XML exports into a local SwiftData store and shows them in the Health Terminal. Phases 1 and 2 are complete; see [project status](Documentation/Developer/PROJECT_STATUS.md). It does not diagnose or give medical advice.

The Xcode project is `PersonalHealthLab.xcodeproj` (Xcode 27 `project.xcproj`). Targets are macOS only, Swift 6. There are no Swift packages and no network code.

## Build

```
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' build
```

## Test

```
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' -only-testing:PersonalHealthLabTests test
```

Tests use synthetic fixtures only. Agents must not open real exports; see [AGENTS.md](AGENTS.md).

## Interactive terminal

The Health Terminal reads the local SwiftData store. That store is filled by one importer, `AppleHealthXMLImporter`, whether the file comes from Data Ingestion or a connected folder. The toolbar's Terminal toggle switches the Overview back to the proof charts.

Choose **Connect personal_health_data folder…** in the status menu and select the parent of the Apple Health export folders. The app reads only export.xml and electrocardiograms/*.csv inside apple_health_export_* directories. Each new or changed export.xml is imported into the store. Records already stored are skipped and counted as duplicates. ECG CSV files are read into memory only. The app checks every 60 seconds while open and on launch, and remembers a read-only security-scoped bookmark when macOS permits. **Disconnect folder** removes that bookmark. Imported records stay in the store. **Refresh now** forces a rescan. If an import fails, the store keeps what it had. **Settings → Erase local store…** deletes the SwiftData records, forgets which exports were already imported, and disconnects the folder. Original export files stay on disk.

Deduplication uses the importer's `recordKey`. ECG files must be 512 Hz in µV. The Health Terminal builds a daily series for every stored observation type. Curated series keep their existing rules: most points are daily sample means, Exercise is summed, and overlapping asleep intervals are merged by local noon-to-noon sleep day. Other stored types use the All Health Data daily rules, including largest-source totals for steps and energy. Day boundaries use the Mac's current time zone, because the store keeps instants and not the offset written in the export. Named dashboards keep their primary charts and add a More series block. Overview, Correlation pair pickers and 3D axis pickers can select any stored series. The correlation matrix stays on six series. Correlations require at least three shared dates and nonzero variation. CPAP accepts nightly CSV summaries and shows labeled examples until import. Lab Biomarkers displays saved results and labeled FAKE previews for missing tests. Both workspaces are excluded from the correlation matrix.

The Metal surface is a smoothed inverse-distance estimate in normalized coordinates. It can extrapolate beyond observed points. Use Points to see the input samples without the estimated grid. The 3D Explorer supports changing axes to any stored series, rotation, zoom, wireframe, and reset. The activity map uses a separate color range per row.

For launch testing, PHL_WORKSPACE selects an initial workspace by its Workspace raw value. The dashboard integration UI test expects imported data in the store. Keep all health stores, test results, and personal screenshots out of source control.

## Project map

- Open [PersonalHealthLab.xcodeproj](PersonalHealthLab.xcodeproj) in Xcode. The app, unit tests, UI tests and scripts have separate folders at the root.
- Start with the [current user guide](Documentation/USER_GUIDE.md). The [archived HTML edition](Documentation/Archive/USER_GUIDE.html) describes an older workflow.
- See [project status](Documentation/Developer/PROJECT_STATUS.md), [plan](Documentation/Developer/MASTER_PROJECT_PLAN.md), [architecture](Documentation/Developer/ARCHITECTURE.md), [Apple references](Documentation/Developer/APPLE_DEVELOPER_REFERENCES.md) and [metric registry](METRIC_REGISTRY.md).

## Synthetic practice files

- **Blood tests** — Open the local FAKE Lab Practice.app in [Practice/Blood Tests](Practice/Blood%20Tests). Check for the FAKE practice banner before importing the [synthetic PDF](Practice/Blood%20Tests/FAKE_Blood_Tests_23.pdf). Quit to clear practice results. The app bundle stays local.
- **Watch** — Use the [six-record XML](Practice/Watch/FAKE_Watch_6_records.xml) in the temporary Apple Health import window.

## Chart reference

[Technical report on graphs and charts](Documentation/CHARTS_TECHNICAL_REPORT.md)

[Data quality, statistics and new dashboard controls](Documentation/REVIEW_WORKFLOWS.md)
