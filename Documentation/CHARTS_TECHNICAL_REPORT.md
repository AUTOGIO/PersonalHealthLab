# PersonalHealthLab | Chart engineering and interpretation

**macOS · 18 December 2026 · SwiftUI, Swift Charts, Accelerate, SwiftData and Metal**

This report describes how a recorded sample becomes a plotted mark. It covers the main Xcode target. The separate FAKE Lab Practice bundle is a snapshot of an earlier build. All numerical examples below are illustrative.

## 2027 Study overview

The study home uses native Swift Charts with real daily values only. Separate points and contiguous line segments do not bridge absent calendar days. The dashed rule is the mean of observed days, not a clinical threshold. Coverage is displayed with count and window length. The personal baseline counts preceding observed days within the selected study scope and does not use pre-study observations. CSV and myAir sources are deliberately separate; generated myAir nights are excluded. The user may switch to all-history scope; the existing Metal 3D Explorer and correlation tools use the same scope.

## 1. Reading a chart

Begin with the source badge, then check the date window, units and number of observations. Select the information button in the toolbar to show or hide explanatory text above the plots. The palette menu changes the display without recalculating a measurement. The app remembers both choices in user defaults.

| Question | Best view | What to check |
|---|---|---|
| What was recorded on a day? | Trend or daily table | Drag to the date. A blank means unavailable. |
| Do two series move together? | Scatter and matrix | Inspect shared days, spread, outliers and r. |
| What does the third measurement add? | 3D Points | Rotate first. Compare the dots with the surface. |
| What voltage did the ECG record? | 2D trace | Inspect the sample time in seconds and voltage in µV. |
| What did the laboratory report? | Blood Tests and Lab Biomarkers | Match component, collection date and original unit against the source document. |

The palette choices are Ocean, Yellow, Red, Piano Black and Green. Piano Black pairs black terminal cards and a black Metal canvas with silver marks. Ocean uses a multicolor height ramp. Other surfaces use the chosen hue with lighter upper levels. Heat scales, stage categories, orange FAKE badges and focus indicators retain their own meanings. **Red and green express a display preference only.** The owner-supplied Giovannini Mare navy 3D logo is the workspace watermark, with lower opacity on analytical and Metal surfaces. The Study hero uses the same mark as a more visible branded backdrop. It ignores pointer input and accessibility focus.

## 2. Measurement and aggregation contract

The terminal reads a dated snapshot. The inspector, daily records and exported Date header show the identifier of the time zone used to build it. The refresh loop rebuilds the snapshot when this identifier changes, even if the observation count stays constant. For stored numeric samples, the Mac's local calendar assigns each start time to a day. The arithmetic mean is the sum of finite values divided by their count. Exercise minutes are summed. A sample mean weights each record equally, so densely sampled hours can dominate. Changing time zone may move a reading across a day boundary.

| Workspace | Measurements | Interpretation |
|---|---|---|
| Overview | HRV in ms, resting heart rate and pulse in bpm, sleep in hours, oxygen saturation in %, exercise in minutes | Inspect the shared cursor across cards. In the alternate overview the linked traces show individual samples and the 3D scatter shows nights. |
| Sleep | Total, deep, core and REM hours, HRV in ms | Compare duration with variability. Stage hours are components of sleep. Adding total sleep to the stages double counts time. |
| Cardio | Pulse and resting rate in bpm, HRV in ms, mass in kg, systolic and diastolic readings in mmHg | HRV is the recorded SDNN measurement. Its daily mean is different from computing an SD across daily pulse values. |
| Respiratory | SpO₂ in %, respiratory rate in breaths/min, estimated breathing disturbances in events/h | The disturbance series follows the numeric mean rule. The chart does not accumulate a nightly event total. |
| Training | Exercise in min, pulse in bpm, HRV in ms, power in W, estimated VO₂ max in mL/kg/min | Power shows the mean of recorded samples. It does not integrate energy. |
| Therapy | Usage in h, AHI in events/h, pressure in cmH₂O, leak in L/min | Daily CSV values when imported. Empty charts stay blank until a CSV is imported. |
| ECG | Lead I voltage in µV and elapsed seconds | One recording at a time. Sample count divided by 512 gives duration in seconds. |
| Blood Tests and Lab Biomarkers | Saved assay or panel component and its reported unit | Each observation is tied to a collection date. Unit strings define separate series. |

**Sleep bucketing.** Split asleep records at local noon using the calendar. Each bucket ends at noon on its labeled date. Sweep unique start and end times as half-open intervals. Generic asleep labels yield to a specific stage. Concurrent distinct specific labels produce Conflict. The sum of disjoint stages including Conflict and Unspecified equals the union of recorded sleep. Awake intervals do not add asleep time. This reconciles reported asleep stages without establishing which device was correct.

**Missingness.** The terminal splits trend lines at gaps longer than a calendar day. A valid zero is a measurement. Empty cards stay blank. They do not fill with generated previews. The inspector's trailing window includes the previous 28 calendar days and excludes the selected day. It counts available days. Sample standard deviation divides the sum of squared deviations by n − 1 and requires two values.

## 3. Chart inventory and interaction

### Trends, bars and time maps

Daily charts place the date horizontally and the metric vertically. Bars change the mark used to represent a value. They do not change aggregation. Click a terminal metric title for its inspector. Latest clears the historical selection. On paired charts the primary line and secondary series share plot space. Compare timing of changes. Equal vertical positions across ms and bpm have no physical equivalence.

The daily intensity map has six rows for HRV, sleep, pulse, SpO₂, REM and exercise. Each row maps its own values using (value − minimum) / max(0.000001, maximum − minimum). Constant rows stay at the low end. A warm tile in one row cannot be ranked against a warm tile in another. Blank tiles have no sample.

The hourly map uses dates as columns and local hours 00–23 as rows. Cell color shows mean pulse. A lower stripe identifies the stage with the most recorded time in that hour. Pulse and stage coverage can differ. Drag to read the hour, bpm and stage. The daily table provides a numerical cross-check when colors are difficult to distinguish.

### Scatter, matrix and correlation terrain

A scatter dot requires values for both metrics on the same date. The matrix repeats this pairing independently for each cell. Selecting a cell changes the comparison. Each pair can therefore have a different sample size. The Accelerate implementation centers each vector by subtracting its mean and computes

    r = dot(centeredX, centeredY) / (length(centeredX) × length(centeredY))

Fewer than three shared days or zero variance produces an unavailable coefficient. Positive values describe a tendency to rise together. Negative values describe opposing changes. A near-zero result can coexist with a curved relationship.

**Reading the respiratory example.** With r = 0.270 and n = 13, the plot contains 13 paired days and a modest positive linear association. The coefficient is dimensionless. It is neither a 27% change in breathing rate nor evidence of a causal effect. Inspect the cluster and individual days before interpreting the number. Repeated observations from one person may be serially dependent. The dashboard supplies no significance test or confidence interval.

On the correlation terrain, X and Y are ordered metric indices and Z is r. Only valid cells contribute vertices to the input set. The diagonal can produce ridges because a varying series correlates perfectly with itself. Reordering the categories can change the surface shape without changing any coefficient. Use the matrix for exact values.

### Research Canvas (dual display)

The companion window reuses the Metal 3D Explorer and observed 2D charts on the same scoped snapshot. Mesh detail can use 48, 72 or 96 vertices per axis; higher-detail fitted meshes are computed on a background task and stale results are discarded. Observed input markers and exact selected-date values are unaffected; only geometry between points becomes finer.

### 3D Explorer and Metal surfaces

Overview and Sleep use sleep hours, HRV and resting rate. Respiratory uses SpO₂, breaths/min and disturbances. The Explorer lets the user choose axes. Only dates present on all three axes contribute to a daily cloud. A scatter may therefore have more dates than the neighboring surface. The header ranges describe the individual series. The renderer normalizes the matched subset independently on each axis.

1. For each coordinate, compute (value − minimum) / (maximum − minimum). A constant coordinate is placed at 0.5.
2. On a default grid of 48 × 48 vertices (47 × 47 cells), compute each sample's squared horizontal distance d² = Δx² + Δy².
3. Assign weight w = 1 / (0.006 + d²)². Clamp Σ(w × z) / Σw to [0, 1] in normalized Z. A constant axis remains centered at 0.5.
4. Construct triangles, project through the camera, and draw the sample markers. Surface and Wireframe share the same computed heights. Points hides the fitted mesh.

Each vertex stores the smallest d² among its inputs. Metal interpolates this quantity across triangles. Surface and Wireframe fade toward dark gray using smoothstep from 0.15² to 0.35² in normalized XY space. At the outer threshold 90% of the shaded color is replaced. This indicates distance to the nearest sample. It does not measure statistical confidence or detect the convex hull. White and orange sample markers and the axis grid bypass the fade.

The regularizing constant keeps weights finite. Even at a sample coordinate the estimate can differ from the sample. Multiple heights at the same horizontal position are blended. The rectangular grid extends into sparsely observed regions and beyond the convex hull. A smooth peak can be supported by one point. Grid construction costs approximately 2,304 × N weight evaluations for N inputs. Camera changes reuse the mesh when the normalized samples are unchanged.

White points represent inputs and the orange point identifies a selection when available. Drag to rotate, use Zoom to change magnification and Reset to restore the camera and surface mode. If Metal is unavailable, daily clouds can use Swift Charts 3D. The ECG trace and numerical matrix remain the alternatives for their respective surfaces.

### ECG trace and stacked strips

The trace uses 512 samples per second. Position selects an offset and Window selects one to six seconds. For sample index i and first visible index f, the 3D path takes every eighth sample and plots

    X = ((i − f) mod 512) / 512 seconds
    Y = floor((i − f) / 512) strip index, starting at zero
    Z = voltage[i] in µV

A complete three-second window contains 1,536 source samples and 192 surface inputs. A point 640 samples after the start has X = 0.25 s and Y = 1. Strips follow the window clock. They are not aligned to beats. Decimation can miss narrow peaks, and smoothing may create apparent continuity between strips. Use the original trace for timing and amplitude. The timeline selects a recording and shows its duration.

### Laboratory history and biomarker dashboard

Vision recognizes document text. The review step lets the user correct the test, component, collection date, value and unit before saving. Verify decimal separators, panel labels and dates against the report. The dashboard accepts finite values with verified, unverified-entry or recorded-zero status. A saved badge indicates storage, without certifying transcription accuracy.

Series are keyed by analyte and unit, sorted by collection time and filtered relative to the latest saved collection across the dashboard. Drag snaps to the closest visible reading. Lines join visits and supply no intermediate measurements. Select ALL when an older series falls outside a recent window. Two records with the same timestamp can overlap.

A missing order code stays hidden until **Show FAKE previews** is on. That switch then draws eight deterministic example points in a unitless demo index. Once that code has a saved result, the example is unused. A partially entered panel can still lack components. A code with older results outside the selected period shows an empty state. Keep the synthetic PDF in the separate practice app. The primary app persists saved imports.

## 4. Implementation and verification

| Component | Source under PersonalHealthLab | Verification |
|---|---|---|
| Preferences and watermark | Views/ContentView.swift, Views/ChartGuide.swift | Change themes, hide explanations, relaunch and check persistence. |
| Buckets and statistics | Analytics/StoreSnapshot.swift, Analytics/HealthStatistics.swift | Test overlapping sleep, constant inputs, gaps and a perfect inverse pair. |
| Main dashboard and alternate overview | Views/HealthTerminal.swift, Charts/ProofViewports.swift | Compare a drag selection with the table, then change timeframe. |
| GPU pipeline | Renderers/MetalSurface.swift | Compare input points with the mesh and rotate after switching themes. |
| Lab review and series | Importers/LabReportReader.swift, Views/LabReportReview.swift, Views/BiomarkerDashboard.swift | In practice, expect 23 order codes and 32 component readings on each of four dates. |

Run the unit suite from the project root on an Apple Silicon Mac with Xcode.

    xcodebuild -project PersonalHealthLab.xcodeproj -scheme PersonalHealthLab -destination 'platform=macOS,arch=arm64' -only-testing:PersonalHealthLabTests test

TerminalTests.chartPresentationResources checks logo lookup, five distinct palette vectors, selected unit descriptions and pipeline availability when a Metal device exists. Automated checks do not evaluate perceptual contrast, layout at every font size or drag behavior. The interaction checks above are a manual acceptance procedure.

## 5. Metric provenance

StoreSnapshot builds an in-memory index from metric and local day to a set of source labels. Contributing records use the same finite-value filter and sleep interval buckets as the plotted series. Device labels use the name field of Apple Health device descriptions. The recording app may differ from the sensor. Display labels are deduplicated, so two devices with identical labels can appear as one. No database migration is required.

Trend headers aggregate distinct recorders across the visible period. The inspector and table resolve one day. A baseline uses the preceding 28 days. Pair and triple tooltips intersect the input dates before resolving the contributing recorders for each input. The terrain header summarizes the available series. Use individual matrix cells for exact pair coverage.

For a new derived chart, supply the input metric names and the dates used by the calculation to HealthTerminal.inputs. Add the definition, declared sources and formula to the metric registry. For a new numeric input register its series name, unit and aggregation rule. Test with multiple sources and one recording outside the selected period.

### Hover rendering and chart scale

The detail workspace owns a transient source card. Each target has an identity, so a delayed exit from an adjacent target cannot clear the current one. Continuous hover updates the source without intercepting gestures. The chart also exposes its source as an accessibility hint. The Metal renderer attaches the target above the rotation gesture layer. Surface, Wireframe and Points use the same input attribution.

Source display labels mask email addresses. Recorder names may still contain personal names. Treat screenshots as private. This display formatting leaves stored observations unchanged.

The two-dimensional scatter view lets Swift Charts infer both domains without requiring zero. Points and Pearson calculations still use the same matched dates. Axis limits can vary with timeframe and pair. Read the values from the axes before comparing the apparent spread across panels.
