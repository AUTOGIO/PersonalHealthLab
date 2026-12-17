# Architecture

Personal Health Lab keeps data and math apart from rendering. Plan v1.5 §5.1 is the flow below. §7.3 is the viewport table. Phase 1 builds the shell, the store, the metric catalog, synthetic fixtures, and two proof viewports. Import, math, and Metal are later phases.

## Layers

1. **Acquisition.** Streaming `XMLParser` for Apple Health, AirMini manual entry plus Vision OCR, and later PDFKit or HealthKit. Phase 1 does not import.
2. **Validation.** Unit and timestamp normalization, and a `DataStatus` that keeps a recorded zero, an unavailable measurement, a confirmed no-therapy night, a missing record, an invalid value, an unverified entry, and a verified entry distinct.
3. **Persistence.** SwiftData entities: `Source`, `ImportBatch`, `HealthObservation` (the plan's Observation; the Swift name does not shadow the Observation framework), `MetricDefinitionRecord`, `SleepSession`, `TherapySession`, `Workout`, `LabResult`, `AnalysisRun`, `UserAnnotation`. Schema version 1 with a migration plan. The on-disk store uses the default sandbox configuration and CloudKit sync is off. If the store cannot be opened, the window shows an error screen. `MetricRegistry` itself is a plain value type, not a SwiftData model. `HealthObservation` keeps the recorded source name, source version, and creation date, plus the original value and unit as written. `value` and `unit` are the canonical pair. `recordKey` is the source identity plus `originalValue` and `originalUnit` exactly as recorded. The canonical number and unit are not part of the key. The key is unique, so the same recorded record cannot be stored twice. Saving a second object with the same key keeps a single row. Indexes on `(metricID, start)` and `(metricID, end)` support lookup by metric and time. `ImportBatch.duplicateCount` is the number of records an importer skipped. `TherapySession` stores `DataStatus`, including a confirmed no-therapy night with the measurement fields left empty. It can link to a `Source`, to `evidenceFileName` (the file name of a screenshot kept in the app container), and to `evidenceSHA256` for that file. Oxygen saturation in an Apple Health export is a 0–1 fraction while the unit attribute stays `%`. `RecordedQuantity` turns that fraction into a canonical percent. Sleeping breathing disturbances use the export unit `count`.
4. **Math.** Later, Swift and Accelerate produce statistics, baselines, correlations, and grids. Views do not compute those. Phase 1 only maps synthetic nights into `TimeSeries` and `ScatterSet3D`.
5. **Presentation.** Viewports draw those values. Window chrome (sidebar, toolbar) uses the system Liquid Glass style. Charts, the metric library, and the inspector sit on an opaque black surface.

Folders under `PersonalHealthLab/`: `App`, `Models`, `Data`, `Analytics`, `Metrics`, `Charts`, `Renderers`, `Views`. `Importers/` is not created until an importer file exists.

## Viewport tiers

| Tier | What Phase 1 hosts | Apple APIs |
| --- | --- | --- |
| 1 | Stacked HRV SDNN and resting heart rate, shared X domain, one crosshair | Swift Charts `LinePlot`, `RuleMark`, `chartXSelection` |
| 2 | Rotatable scatter of sleep duration, HRV SDNN, and resting heart rate | Swift Charts `Chart3D`, `PointMark` |
| 3 | Not in this phase | Metal spectrograms and density |
| 4 | Not in this phase | RealityKit lattices |

Both proof viewports are labeled synthetic demo data. They read `ViewportDataProviding` and do not load fixtures themselves. Phase 1 installs `SyntheticViewportData`. A later phase can replace that provider. There is no fitted surface.

## Night dates

A night belongs to the Gregorian calendar day of its end instant, in the time zone passed to `NightDateAssignment`. A session that starts in the evening and ends the next morning belongs to that morning. If the end is missing, the start instant is used. The stored night date is midnight at the start of that calendar day in that time zone.

Synthetic fixtures use UTC. A later import will pass the offset stored on the record. The Mac's current time zone is not applied silently.

## Phase 2 importer

Do not use the `#Unique` replace-on-save behaviour to deduplicate. Before inserting, check existing `recordKey` values for the batch, skip duplicates, and add that skip count to `ImportBatch.duplicateCount`. A replace would move a record onto the newer import batch and hide the duplicate count the plan's benchmarks require.
