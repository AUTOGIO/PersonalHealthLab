# Project status

Updated 2026-12-18. History of Phases 0 and 1: [Archive/PROJECT_HISTORY.md](../Archive/PROJECT_HISTORY.md).

## Current state

- Phases 1 and 2 are complete. Parts of Phases 4, 5, 6 and 9 are built: Accelerate statistics, the Health Terminal, Blood Tests and Lab Biomarkers, the Metal surface and 3D Explorer. Phase 3 (AirMini entry and OCR) is not started.
- One data pipeline. A connected export folder and Data Ingestion both go through `AppleHealthXMLImporter` into one SwiftData store. The Terminal reads the store through `Analytics/StoreSnapshot`. ECG CSVs are read into memory only.
- Sleep is split at local noon and stages are reconciled in `Analytics/ReviewMath`, with a Conflict series for disagreeing stages.
- Descriptive statistics (summary, Pearson r on shared days, the 28-day baseline) live in `Analytics/HealthStatistics` on Accelerate, with known-answer tests.
- CPAP shows imported nightly CSV values, or labeled examples until a CSV is imported. An optional local myAir study is read from `myair-study.json`.
- **Copy daily table for Excel** in the status menu copies one row per day and one column per metric to the clipboard as tab-separated text. It goes to the clipboard because the sandbox keeps user-selected files read-only.
- Unit tests: `xcodebuild ... -only-testing:PersonalHealthLabTests test` → `** TEST SUCCEEDED **`, 68 tests in 10 suites, 2026-12-18.

## Open items

- Day boundaries use the Mac's current time zone. The store keeps instants, not the export's offset.
- The acceptance criteria of plan v1.5 live only in the external plan, which agents may not read. Copy them into [MASTER_PROJECT_PLAN.md](MASTER_PROJECT_PLAN.md).
- `Documentation/Archive/USER_GUIDE.html` describes the retired folder snapshot. `Documentation/USER_GUIDE.md` is current.
- `Scripts/dashboard_data.py` is unused and awaits the owner's decision to delete it.
- The UI test `DashboardNavigationTests` needs imported data in the store and is not part of the unit run.
- No backup destination was found in Phase 0. Back up the store directory before relying on it.
- The Metal toolchain component was missing in Phase 0, so offline `.metal` compilation fails. The surface compiles its shaders at runtime.
