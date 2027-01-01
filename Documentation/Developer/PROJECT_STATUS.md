# Project status

Dashboard review, 2026-12-20. Track A visual checks from 2026-12-19 remain below. Old archived docs and Practice app bundles were removed from the project folder on 2027-01-01 (recoverable in Trash).

## Current state

- Phases 1 and 2 are complete. Parts of Phases 4, 5, 6 and 9 are built: Accelerate statistics, the Health Terminal, Blood Tests and Lab Biomarkers, the Metal surface and 3D Explorer. Phase 3 (AirMini entry and OCR) is not started.
- One data pipeline. A connected export folder and Data Ingestion both go through `AppleHealthXMLImporter` into one SwiftData store. The Terminal reads the store through `Analytics/StoreSnapshot`. ECG CSVs are read into memory only.
- `StoreSnapshot` builds a daily series for every stored observation type. Curated series keep their existing rules: most points are daily sample means, Exercise is summed, and overlapping asleep intervals are merged by local noon-to-noon sleep day. Other stored types use `MetricCatalog` daily rules, including largest-source totals for steps and energy. Series units live on `HealthSnapshot.seriesUnits`.
- Named dashboards keep their primary charts and add a **More series** block for the matching extra types. Overview can pick any stored series. Correlation pair pickers and 3D axis pickers can use any snapshot series. The correlation matrix and terrain stay on HRV, Sleep, Pulse, SpO₂, REM and Exercise.
- Sleep is split at local noon and stages are reconciled in `Analytics/ReviewMath`, with a Conflict series for disagreeing stages.
- Descriptive statistics (summary, Pearson r on shared days, the 28-day baseline) live in `Analytics/HealthStatistics` on Accelerate, with known-answer tests.
- CPAP shows imported nightly CSV values. Empty CPAP charts stay blank until a CSV is imported. An optional local myAir study is read from `myair-study.json` and opens on recorded nights only. Its ranges count calendar days; gaps stay missing, and an absent mask-seal word is labeled Unknown (not recorded).
- **Copy daily table for Excel** in the status menu copies one row per day and one column per metric to the clipboard as tab-separated text. It goes to the clipboard because the sandbox keeps user-selected files read-only. The table includes every snapshot series.
- macOS arm64 test run on 2026-12-21 passed. PersonalHealthLabTests passed 101 Swift Testing tests and 2 XCTest benchmarks (103 tests total). DashboardNavigationTests passed both navigation and evidence checks in the 2026-12-21 interactive Mac session. If XCTest times out enabling automation, unlock the Mac, respond to the macOS automation prompt and rerun the suite with a single runner.

## 2026-12-30 corrective verification

- Corrected the myAir study's date-range selection to use inclusive calendar days even with sparse screenshots. Existing recorded and FAKE labels remain unchanged.
- Corrected missing mask-seal words to show Unknown (not recorded); no saved values are changed.
- Owner-requested ECG context labels and group filters separate Resting from Post-exercise recordings, with explicit Unlabelled state and no inference. Subsequent full macOS arm64 run passed 116 Swift Testing cases plus 2 XCTest benchmarks, including label round-trip, filtering, new-import default and correction.
- Full macOS arm64 unit run passed: 115 Swift Testing cases and 2 XCTest benchmarks (117 total). Includes regression tests for sparse dates, missing seal labels, and a synthetic SwiftData folder copy/restore with stored records and explicit unavailable/zero values preserved.
- Build and installed app signature verified. This does not close the full Phase 3–5 acceptance gate or prove restoration of preferences/external files.

## 2027 Study workspace (2026-12-30)

- Owner-approved native study home, date isolation across recorded analytical workspaces, separate history scope, and user-controlled AI report preview.
- Existing raw records, local store and research dashboards retained. Lab record management and import history remain full-history.
- External AI report is intentionally user-reviewed and copied to a provider manually; direct API integration is a separate future decision. No clinical inference.
- Verification: full macOS arm64 test suite passed (120 Swift Testing cases, two XCTest import benchmarks and one visual-render test). Final branded synthetic visual render and dedicated UI test for the scope switch and AI report preview passed. Signed app installed and reopened in Study; existing export bookmark and import fingerprints retained.

## Contextual AI Analyst (2026-12-30)

- Owner requested one analyst across workspaces. Toolbar prepares a locally calculated evidence packet for the current tab using the study scope, relevant metrics, selected axes/ECG group where applicable and explicit source limitations. Labs separate components and units; administrative pages use metadata only. The preview and manual provider handoff are shared.
- No raw ECG waveform, logged symptom text, clinical inference or automatic external data transfer.
- Validated 125 Swift Testing cases plus three XCTest benchmark/visual cases, and two focused UI tests covering Study, ECG Studio and Correlation Matrix. Final build signed/verified, installed, and reopened in ECG Studio; existing scope and export bookmark retained.

## Dual-display Research Canvas (2026-12-30)

- Owner requested the useful Metal Playground controls and a stronger overall research workflow. Added a second native display window sharing scope and snapshot, axis presets, coverage, selected-day values, paired-date evidence and contextual AI review.
- Finer mesh resolution uses a background calculation and retains observed points. No second database, data import, record edits, raw-data transfer or clinical inference.
- Verified 127 Swift Testing cases and three XCTest benchmark/visual tests, plus a focused synthetic companion-window UI test. Inspected the actual synthetic live Metal canvas; improved AppKit sizing and added Fill Display. Final signed build installed and both study and research windows placed on separate ultrawide displays; Yabai remains running.

## Track A — MVP gate pending owner review

- Surface and Wireframe clamp normalized heights and fade sparse regions. Points keeps the original markers. See the [technical report](../CHARTS_TECHNICAL_REPORT.md).
- Coverage rounds to the nearest whole percent. The inspector, daily records and Excel date column identify the snapshot time zone.
- DashboardNavigationTests uses a fresh in-memory test session seeded from SyntheticFixtures. Its simulated lab order, study nights and isolated preferences require no imported records or connected folder.
- In Settings, choose **Reveal Store Folder**. Finder selects the SwiftData store. Quit the app and copy its containing folder with all companion files. This helper opens Finder only. Calendar notes and lab intervals live in preferences and need separate backup.
- In Settings, choose **Erase local store…** to delete SwiftData records, forget imported export fingerprints, and disconnect the folder. Original export files stay on disk. CPAP CSV nights, calendar notes, `lab-order.json` and `myair-study.json` are outside that store.

### Track A visual checks

Xcode Metal API Validation exposed a crash when the marker pass supplied a nil depth state. The pass now always draws markers without writing depth. The validated synthetic run displayed faded corners and visible observations. Coverage showed 67% for 20 of 30 days, with America/Fortaleza as the local zone. Both DashboardNavigationTests passed in Xcode, including switching through Wireframe, Points and Surface. The 2026-12-19 macOS build, 73 Swift Testing cases and two XCTest cases passed.

On macOS, the synthetic run showed rounded coverage and the same zone in the inspector and daily records. After relaunch, the isolated test database and preferences displayed the saved lab result, interval and calendar note. Finder exposed the temporary store through **Reveal Store Folder**. The Metal framebuffer showed faded edges, distinct Surface, Wireframe and Points modes, white markers and a selected orange marker. The numerical clamp and therapy model round-trip are covered by unit tests.

Run the navigation suite from a logged-in desktop with the following command.

```sh
xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' -parallel-testing-enabled NO -only-testing:PersonalHealthLabUITests/DashboardNavigationTests test
```

## Open items

- Day boundaries use the Mac's current time zone. The store keeps instants, not the export's offset.
- Review the [Phase 3–5 checklist](MASTER_PROJECT_PLAN.md#phase-35-acceptance-review) derived from v1.5 before closing the MVP gate.
- The Metal toolchain component was missing in Phase 0, so offline `.metal` compilation fails. The surface compiles its shaders at runtime.

### Retired snapshot workflow

The legacy snapshot generator and archived guides were removed from the project folder on 2027-01-01. Use the [current user guide](../USER_GUIDE.md) for the SwiftData pipeline.

## Phase 1 Health-Dashboard-inspired upgrade (2027-01-01)

Implemented and installed as a Release build in `~/Applications/my-apps/PersonalHealthLab.app`: Doctor PDF + clinical ECG print (25 mm/s × 10 mm/mV, calibration pulse, scoped, symptoms opt-in), global date-range filter with drill/widen/custom on top of 2027 Study/All history, dismissible disclaimer banner + Settings reset + sidebar footer counts. Unit tests: 133 passed. Parked: readiness/index formula, cloud/local Ask, backup zip, Environment page, purge. Therapy/Labs/Blood/All-Data views still use scope + their own period controls; global range currently covers Study, terminal workspaces, ECG, daily table, Research Canvas, Doctor Report.
