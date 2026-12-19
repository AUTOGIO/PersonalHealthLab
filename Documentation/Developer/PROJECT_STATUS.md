# Project status

Track A review, 2026-12-19. History of Phases 0 and 1: [Archive/PROJECT_HISTORY.md](../Archive/PROJECT_HISTORY.md).

## Current state

- Phases 1 and 2 are complete. Parts of Phases 4, 5, 6 and 9 are built: Accelerate statistics, the Health Terminal, Blood Tests and Lab Biomarkers, the Metal surface and 3D Explorer. Phase 3 (AirMini entry and OCR) is not started.
- One data pipeline. A connected export folder and Data Ingestion both go through `AppleHealthXMLImporter` into one SwiftData store. The Terminal reads the store through `Analytics/StoreSnapshot`. ECG CSVs are read into memory only.
- Sleep is split at local noon and stages are reconciled in `Analytics/ReviewMath`, with a Conflict series for disagreeing stages.
- Descriptive statistics (summary, Pearson r on shared days, the 28-day baseline) live in `Analytics/HealthStatistics` on Accelerate, with known-answer tests.
- CPAP shows imported nightly CSV values, or labeled examples until a CSV is imported. An optional local myAir study is read from `myair-study.json`.
- **Copy daily table for Excel** in the status menu copies one row per day and one column per metric to the clipboard as tab-separated text. It goes to the clipboard because the sandbox keeps user-selected files read-only.
- macOS arm64 build passed. PersonalHealthLabTests passed 73 Swift Testing tests across 11 suites and 2 XCTest benchmarks. DashboardNavigationTests passed both navigation and evidence checks in an interactive Mac session. If XCTest times out enabling automation, unlock the Mac, respond to the macOS automation prompt and rerun the suite with a single runner.

## Track A — MVP gate pending owner review

- Surface and Wireframe clamp normalized heights and fade sparse regions. Points keeps the original markers. See the [technical report](../CHARTS_TECHNICAL_REPORT.md).
- Coverage rounds to the nearest whole percent. The inspector, daily records and Excel date column identify the snapshot time zone.
- DashboardNavigationTests uses a fresh in-memory test session seeded from SyntheticFixtures. Its simulated lab order, study nights and isolated preferences require no imported records or connected folder.
- In Settings, choose **Reveal Store Folder**. Finder selects the SwiftData store. Quit the app and copy its containing folder with all companion files. This helper opens Finder only. Calendar notes and lab intervals live in preferences and need separate backup.

### Track A visual checks

On macOS, the synthetic run showed rounded coverage and the same zone in the inspector and daily records. After relaunch, the isolated test database and preferences displayed the saved lab result, interval and calendar note. Finder exposed the temporary store through **Reveal Store Folder**. The Metal framebuffer showed faded edges, distinct Surface, Wireframe and Points modes, white markers and a selected orange marker. The numerical clamp and therapy model round-trip are covered by unit tests.

Run the navigation suite from a logged-in desktop with the following command.

```sh
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' -parallel-testing-enabled NO -only-testing:PersonalHealthLabUITests/DashboardNavigationTests test
```

## Open items

- Day boundaries use the Mac's current time zone. The store keeps instants, not the export's offset.
- The acceptance criteria of plan v1.5 live only in the external plan, which agents may not read. Copy them into [MASTER_PROJECT_PLAN.md](MASTER_PROJECT_PLAN.md).
- The Metal toolchain component was missing in Phase 0, so offline `.metal` compilation fails. The surface compiles its shaders at runtime.

### Ready for owner confirmation

- [ ] Decide whether to retire `Scripts/dashboard_data.py`. Retained.
- [ ] Decide whether to retire `Documentation/Archive/USER_GUIDE.html`. Retained. The current guide is `Documentation/USER_GUIDE.md`.
