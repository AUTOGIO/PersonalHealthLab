# Architecture

Updated 2026-12-18. Personal Health Lab keeps data and math apart from rendering. Plan v1.5 §5.1 is the flow below. §7.3 is the viewport table. Phases 1 and 2 are complete. Parts of Phases 4, 5, 6 and 9 are built. Phase 3 (AirMini entry and OCR) is not started. See [PROJECT_STATUS.md](PROJECT_STATUS.md).

## Data flow

Apple Health export folder or a chosen XML file → `AppleHealthXMLImporter` → SwiftData store → `Analytics/StoreSnapshot` → `HealthSnapshot` (daily series) → Health Terminal views.

There is one importer and one on-disk store. `Views/DashboardRefresh` scans a connected folder every 60 seconds and on launch. Data Ingestion imports a single file. Both call the same importer and write to the same container. **Start empty test session** opens a separate in-memory container that is discarded when it closes. **Settings → Erase local store…** deletes every SwiftData record, clears the remembered export fingerprints, and disconnects the folder. Original export files are not deleted.

## Layers

1. **Acquisition.** `Importers/AppleHealthXMLImporter` streams Apple Health XML with `XMLParser` on one `@ModelActor`. `AppleHealthTypeMap` maps HealthKit identifiers to registry IDs. Unmapped types are counted as unsupported. ECG CSV files (512 Hz, µV) are read into memory only. `Importers/LabReportReader` rasterizes PDFs and photos and uses on-device Vision text recognition. The user reviews every draft before a lab result is saved. AirMini entry and HealthKit are not implemented.
2. **Validation.** Unit and timestamp normalization, and a `DataStatus` that keeps a recorded zero, an unavailable measurement, a confirmed no-therapy night, a missing record, an invalid value, an unverified entry, and a verified entry distinct. Oxygen saturation in an export is a 0–1 fraction while the unit attribute stays `%`. `RecordedQuantity` turns that fraction into a canonical percent. Sleeping breathing disturbances accept `count`, `count/h` or `events/h`. Rows with other units are excluded from summaries and counted as rejected.
3. **Persistence.** SwiftData entities: `Source`, `ImportBatch`, `HealthObservation` (the plan's Observation; the Swift name does not shadow the Observation framework), `MetricDefinitionRecord`, `SleepSession`, `TherapySession`, `Workout`, `LabResult`, `AnalysisRun`, `UserAnnotation`. Schema version 1 with a migration plan whose `stages` list is empty until a second version exists. The store uses the default sandbox location and CloudKit is off. If the store cannot be opened, the window shows `StoreFailureView`. `MetricRegistry` is a plain value type, not a SwiftData model.
   - `HealthObservation` keeps the recorded source name, source version, device and creation date, plus the original value and unit as written. `value` and `unit` are the canonical pair. `recordKey` is the source identity plus `originalValue` and `originalUnit` exactly as recorded. It is unique. Indexes on `(metricID, start)` and `(metricID, end)` support lookup by metric and time.
   - Deduplication: the importer checks existing `recordKey` values before inserting, skips duplicates and adds the skip count to `ImportBatch.duplicateCount`. Do not rely on the `#Unique` replace-on-save behaviour. A replace would move a record onto the newer batch and hide the duplicate count. Comparison ignores the `HKDevice: 0x…` address in the device text, because it can differ between exports. Stored keys keep the raw text. `ImportChanges` writes changed and missing counts into `ImportBatch.perTypeJSON` when an import completes. Workouts are matched by activity type, start and end.
   - Outside SwiftData: the lab order list is `lab-order.json` and the optional myAir study is `myair-study.json`, both in Application Support. Imported CPAP CSV nights and calendar notes are kept in user defaults (`therapy-v1`, `review-text-v1`).
4. **Math.** `Analytics/StoreSnapshot` builds a daily series for every stored metric. Day boundaries use the time zone the caller passes, which is the Mac's current zone, because the store keeps instants and not the export's offset. Curated Terminal series keep their existing rules: most are daily means, Exercise is summed, and asleep records are split at local noon. Other stored types use `Analytics/MetricCatalog` daily rules: means, largest-source totals, or category counts. Series units are stored on `HealthSnapshot.seriesUnits`. `Analytics/ReviewMath` reconciles stages: duplicates count once, a specific stage wins over generic asleep, and concurrent different stages go to Conflict. `Analytics/HealthStatistics` computes summaries, Pearson r on shared days and the 28-day baseline on Accelerate, with known-answer tests. `Analytics/DailyTable` writes every snapshot series as a table for Excel. Views do not compute statistics.
5. **Presentation.** `Views/HealthTerminal` and the workspace views draw `HealthSnapshot`. Named dashboards keep their primary charts and add a **More series** block for other stored types grouped by `MetricCatalog.dashboardGroup`. Overview, Correlation pair pickers and 3D axis pickers can use any snapshot series. The correlation matrix and terrain stay on HRV, Sleep, Pulse, SpO₂, REM and Exercise. Window chrome (sidebar, toolbar) uses the system Liquid Glass style. Charts, the metric library and the inspector sit on an opaque surface. The proof viewports in `Charts/ProofViewports` read `ViewportDataProviding` and show synthetic data until the store has imported records.

Folders under `PersonalHealthLab/`: `App`, `Models`, `Data`, `Importers`, `Analytics`, `Metrics`, `Charts`, `Renderers`, `Views`. The Xcode groups are synchronized folders, so a new Swift file in one of them is built without a project-file edit.

## Viewport tiers

| Tier | What is built | Apple APIs |
| --- | --- | --- |
| 1 | Stacked HRV SDNN and resting heart rate, shared X domain, one crosshair | Swift Charts `LinePlot`, `RuleMark`, `chartXSelection` |
| 2 | Rotatable scatter of sleep duration, HRV SDNN, and resting heart rate | Swift Charts `Chart3D`, `PointMark` |
| 3 | Inverse-distance surface over normalized samples (`Renderers/MetalSurface`), 48 × 48 grid, shaders compiled from source at runtime | Metal |
| 4 | Not built | RealityKit lattices |

Tiers 1 and 2 are the proof viewports. The Health Terminal also uses `Chart3D` for daily clouds and the Metal surface for 3D Explorer and the correlation terrain. The surface is an estimate and can extrapolate beyond the samples. See [CHARTS_TECHNICAL_REPORT.md](../CHARTS_TECHNICAL_REPORT.md).

## Night dates

A night belongs to the Gregorian calendar day of its end instant, in the time zone passed to `NightDateAssignment`. A session that starts in the evening and ends the next morning belongs to that morning. If the end is missing, the start instant is used. The stored night date is midnight at the start of that calendar day in that time zone.

Synthetic fixtures use UTC. The Health Terminal does not use `NightDateAssignment`. It assigns sleep to the local noon-to-noon day described under Math.
