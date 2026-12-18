# Project status

Updated 2026-12-18.

## Current state

- Committed: Phase 1 shell and schema, Phase 2 Apple Health importer (`82f25ab`), lab report reader and Blood Tests view, Health Terminal with Metal surface and new workspaces.
- One data pipeline. A connected export folder and Data Ingestion both go through `AppleHealthXMLImporter` into SwiftData. The Terminal reads the store through `Analytics/StoreSnapshot`. ECG CSVs are read into memory only.
- Descriptive statistics (summary, Pearson r on shared days, the person's own 28-day baseline) live in `Analytics/HealthStatistics` on Accelerate, with known-answer tests. The inspector shows the baseline's n.
- `xcodebuild ... -only-testing:PersonalHealthLabTests test` → `** TEST SUCCEEDED **`, 55 tests in 8 suites.
- Phase 3 (AirMini entry and OCR) is not done. Parts of Phases 5, 6 and 9 were built ahead of it.

## Open items

- Day boundaries use the Mac's current time zone. The store keeps instants, not the export's offset.
- `Documentation/Archive/USER_GUIDE.html` still describes the retired folder snapshot. `Documentation/USER_GUIDE.md` is current.
- `Scripts/dashboard_data.py` is unused and awaits the owner's decision to delete it.
- The UI test `DashboardNavigationTests` needs imported data in the store and was not run here.

## History

Phase 0 report: approved, 2026-12-17, read-only.

## Phase 0 — verified

From the Phase 0 report, not re-measured in Phase 1.

- Mac mini M6 (`Mac18,5`), 12 CPU cores (2 super, 4 performance, 6 efficiency), 12-core GPU, Metal 4 and hardware ray tracing, 24 GB unified memory.
- macOS 27.4 (26D5036g), newer than the plan’s 27.3. Xcode 27.3. Swift 6.4.4. SDK MacOSX27.3.
- Display in use: 2560×1080 at 100 Hz, SDR. The plan assumed 3840×1080 at 120 Hz.
- FileVault is on. About 324 GiB free. Time Machine has no destination.
- Swift Charts symbols used by later phases are in the SDK, including `LinePlot` and `Chart3D`. Foundation Models reported available. The Metal toolchain component is missing, so offline `.metal` compile fails. That blocks Phase 9 precompiled shaders only.
- Native HealthKit in an unsigned, unentitled CLI probe returned not available. That check is inconclusive. XML import stays the MVP path.
- No reusable Metal project source was on disk.

## Phase 0 — gaps

- Sleeping wrist temperature was absent from the exports that were counted. The metric is in the registry as unavailable.
- Some series cover a short span, so later correlations will have a small sample count and must say so.
- No AirMini screenshot was on disk. Manual entry comes before OCR.
- Exports overlap and are cumulative. Deduplication is a Phase 2 requirement, not done here.

## Phase 0 — risks

| Risk | Severity | Notes |
| --- | --- | --- |
| No backup destination | High for a later real store | Time Machine or a copy of the store directory before real imports |
| Metal toolchain missing | Phase 9 only | Not an MVP blocker |
| Display is 2560×1080 SDR at 100 Hz | Low | Window default is 2400×960 so it fits this display |
| Wrist temperature missing, short history | Medium for later analysis | Registry marks wrist temperature unavailable |
| AirMini layout unknown | Medium | No importer in Phase 1 |
| HealthKit probe inconclusive | Low | XML remains the MVP path |
| OS 27.4, SDK 27.3 | Low | Deployment target is 27.3 |

## Phase 1

Implemented in this working tree: shell, schema version 1, metric registry, synthetic fixtures, two proof viewports, Swift Testing unit tests. No importer. No commit.

Review fixes in the same tree: breathing disturbances use unit `count`; observations store provenance, the original value and unit, a unique `recordKey`, and metric/time indexes; therapy nights store `DataStatus`, a source, an optional screenshot file name, and `evidenceSHA256`; `ImportBatch` stores `duplicateCount`; the therapy-score text no longer claims how myAir and AirMini relate, and its ResMed sources are unconfirmed; the synthetic export stores oxygen saturation as a 0–1 fraction with unit `%`; charts take `ViewportDataProviding`; a store failure shows an error screen; night dates follow the end instant's calendar day.

The migration plan lists SchemaV1 only. `stages` is empty because a migration stage needs a second version.

Verification on 2026-12-17, after the review fixes, scheme `PersonalHealthLab`, destination `platform=macOS,arch=arm64`:

- `xcodebuild ... build` → `** BUILD SUCCEEDED **`
- `xcodebuild ... -only-testing:PersonalHealthLabTests test` → `** TEST SUCCEEDED **` (11 tests, 2 suites)
- `grep -rn "print(" PersonalHealthLab PersonalHealthLabTests` → no matches
- `git status` shows no path from `personal_health_data`

The template UI test file is unchanged. Run once from Xcode (`PersonalHealthLabUITests/example()`): passed.
