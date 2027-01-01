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

## 2027 Study

The app starts at the 2027 Study, a focused native Swift Charts review of sleep, resting heart rate, HRV, exercise, respiratory measurements and separately sourced CPAP/myAir data. The persistent **Scope** control switches analytical views, ECG records, lab trends and daily-table exports between January 1, 2027 onward and **All history**. Data Ingestion and Blood Tests record management retain full history. No records are erased. Missing days remain absent; no synthetic data enters the study.

**AI Analyst** is available in every workspace and previews a locally computed, tab-aware evidence report, with sample counts, units, coverage, and descriptive paired-day statistics. Copy only after reviewing it; Open ChatGPT or Open Claude opens the respective website without transmitting the report. The user chooses whether to paste it. No API key, external dependency, automatic network transfer or inference of medical conclusions.

## Dual-display Research Canvas

Open **Research Canvas** from the primary window (⌘⇧R). The companion is placed on another available display and shares the main app's in-memory snapshot, current study/history scope and timeframe; it never starts another import or opens another data store. Choose three distinct recorded series, examine matched-day coverage, rotate the native Metal landscape, select a day and preview a contextual AI report. CPAP CSV and myAir series are kept separate. Mesh detail changes only fitted geometry; observed points are unchanged. Finer surfaces are computed off the main thread.

## Interactive terminal

The Health Terminal reads the local SwiftData store. That store is filled by one importer, `AppleHealthXMLImporter`, whether the file comes from Data Ingestion or a connected folder. The toolbar's Terminal toggle switches the Overview back to the proof charts.

Choose **Connect personal_health_data folder…** in the status menu and select the parent of the Apple Health export folders. The app reads only export.xml and electrocardiograms/*.csv inside apple_health_export_* directories. Each new or changed export.xml is imported into the store. Records already stored are skipped and counted as duplicates. ECG CSV files are read into memory only. The app checks every 60 seconds while open and on launch, and remembers a read-only security-scoped bookmark when macOS permits. **Disconnect folder** removes that bookmark. Imported records stay in the store. **Refresh now** forces a rescan. If an import fails, the store keeps what it had. **Settings → Erase local store…** deletes the SwiftData records, forgets which exports were already imported, and disconnects the folder. Original export files stay on disk.

Deduplication uses the importer's `recordKey`. ECG files must be 512 Hz in µV. In ECG Studio, owner-entered Resting and Post-exercise context labels are stored locally by recording and can filter the timeline; new readings start unlabelled. The labels do not change the CSV or Apple Watch classification. The Health Terminal builds a daily series for every stored observation type. Curated series keep their existing rules: most points are daily sample means, Exercise is summed, and overlapping asleep intervals are merged by local noon-to-noon sleep day. Other stored types use the All Health Data daily rules, including largest-source totals for steps and energy. Day boundaries use the Mac's current time zone, because the store keeps instants and not the offset written in the export. Named dashboards keep their primary charts and add a More series block. Overview, Correlation pair pickers and 3D axis pickers can select any stored series. The correlation matrix stays on six series. Correlations require at least three shared dates and nonzero variation. CPAP accepts nightly CSV summaries and charts only imported nights. The myAir screenshot study filters by calendar dates and labels a missing mask-seal word as unknown rather than inferring an assessment. Lab Biomarkers displays saved results; FAKE previews for missing tests stay off until Show FAKE previews is turned on. Both workspaces are excluded from the correlation matrix.

The Metal surface is a smoothed inverse-distance estimate in normalized coordinates. It can extrapolate beyond observed points. Use Points to see the input samples without the estimated grid. The 3D Explorer supports changing axes to any stored series, rotation, zoom, wireframe, and reset. The activity map uses a separate color range per row.

For launch testing, PHL_WORKSPACE selects an initial workspace by its Workspace raw value. The dashboard integration UI test expects imported data in the store. Keep all health stores, test results, and personal screenshots out of source control.

## Project map

- Open [PersonalHealthLab.xcodeproj](PersonalHealthLab.xcodeproj) in Xcode. The app, unit tests, UI tests and scripts have separate folders at the root.
- Start with the [current user guide](Documentation/USER_GUIDE.md).
- See [project status](Documentation/Developer/PROJECT_STATUS.md), [plan](Documentation/Developer/MASTER_PROJECT_PLAN.md), [architecture](Documentation/Developer/ARCHITECTURE.md), [Apple references](Documentation/Developer/APPLE_DEVELOPER_REFERENCES.md) and [metric registry](METRIC_REGISTRY.md).

## Synthetic practice files

- Synthetic files only: the [synthetic PDF](Practice/Blood%20Tests/FAKE_Blood_Tests_23.pdf) and the [six-record XML](Practice/Watch/FAKE_Watch_6_records.xml). Old Practice app bundles were removed from the project folder on 2027-01-01 (recoverable in Trash); do not import synthetic files into the real store.

## Chart reference

[Technical report on graphs and charts](Documentation/CHARTS_TECHNICAL_REPORT.md)

[Data quality, statistics and new dashboard controls](Documentation/REVIEW_WORKFLOWS.md)

## Doctor Report and global date range

**Doctor Report** in the toolbar builds a scoped PDF (cover, coverage, descriptive summary, labs in range, optional latest ECG as a 25 mm/s × 10 mm/mV pink-grid strip with calibration pulse; symptoms opt-in only). PDFs save in the app container under `Documents/DoctorReports`; Print uses the system panel. The toolbar date-range menu (presets, custom, drill/widen) applies on top of Scope in the main analytical workspaces, ECG, daily-table copy, Research Canvas and Doctor Report. A dismissible disclaimer banner can be reset in Settings.
