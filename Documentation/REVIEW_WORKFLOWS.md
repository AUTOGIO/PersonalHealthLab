# Data quality and analysis | Operator guide

Open a recorded dashboard and choose **Data quality & analysis**. Start with coverage. Check original observations before drawing conclusions from an apparently unusual value.

## Fourteen screens at a glance

| Screen | How to read it | What to verify |
|---|---|---|
| 01 Overview | Daily variability and resting rate use different units. The surface height is resting rate. | Check the source of each line and the matched-day count. |
| 02 Daily detail | Cards round numbers. The table gives more precision. | Compare the same row across columns. A dash is missing. |
| 03 Refresh | Auto refresh checks a connected export folder. | Compare the latest observation with the export date. |
| 04 Sleep relationship | Right means more sleep. Up means higher SDNN. | Check whether one dot dominates the slope. |
| 05 Sleep stages | Compare the union of sleep with the reconciled stages. | Check Conflict and Unspecified hours. |
| 06 Cardio | Height on this surface is HRV. | Daily pulse includes activity. Resting rate is a separate series. |
| 07 Correlation | Select a pair in the matrix. Color indicates sign and magnitude. | Counts differ by pair. The diagonal compares a series with itself. |
| 08 Pair audit | Read the two daily lines against the same dates. | Check the result after omitting one date. |
| 09 Respiratory | Compare daily oxygen with respiration. Height represents breathing disturbances. | Review samples and original units before interpreting an extreme. |
| 10 Training | Compare accumulated minutes with pulse, then change the lag. | Duration alone cannot describe intensity. |
| 11 ECG | X is elapsed time. Y is voltage. The 3D strips slice clock seconds. | Compare aligned candidates against the original trace. |
| 12 Labs | Each saved mark represents a collection date. | Copy the actual reference interval and match the unit. |
| 13 Explorer | Select axes, rotate Points, then compare the fitted surface. | Click a white marker for the recorded combination. |
| 14 Ingestion | Read supported records, inserted rows, duplicates and skipped types separately. | Run the unsupported inventory to identify unmapped units and types. |

## Contextual AI Analyst

Select AI Analyst in the toolbar from any workspace. The packet reflects the selected scope and relevant evidence; correlation and 3D use selected axes, ECG uses the selected recording group and labels, laboratory results are separated by component and unit, and administrative reviews include coverage or definitions only. Inspect it before copying; provider websites open without sending it.

## Two-display research canvas

Open Research Canvas from the primary window. Its evidence desk reports actual shared-date coverage, selected-day values and descriptive pairings. Use the existing Metal controls or 2D comparisons. The scope and timeframe are controlled by the main workspace; the canvas never creates a second import process.

## Study scope

Select 2027 Study or All history from the app's Scope control. Earlier records remain intact; the study scope excludes them from charts, paired dates, rolling averages, baseline and copied daily tables. Missing values stay missing. The study's AI report presents selected-window observed-day summaries and descriptive shared-day counts; it is reviewed and explicitly copied by the owner.

## Data quality

**Coverage** counts dates present per metric divided by the number of calendar days from the later of the window start and the earliest snapshot date through the latest date, inclusive. Calendar coverage does not measure recording duration within each day. The displayed percentage rounds to the nearest whole percent, with halfway values rounded up. For example, 2 of 3 days displays 67% and 1 of 8 displays 13%. Previews are excluded.

**Sleep** uses local noon boundaries. Duplicate asleep intervals count once. Specific stages take precedence over generic asleep. Concurrent different specific stages go to Conflict. A reported awake interval cannot by itself establish which conflicting device is correct. The chart describes recorded sleep only.

**Disturbances** accepts Apple’s count label for the sleeping breathing disturbances identifier and explicit count/h or events/h. It preserves the exported numeric value. See [Apple’s breathing disturbances paper](https://www.apple.com/nz/health/pdf/sleep-apnea/Sleep_Apnea_Notifications_on_Apple_Watch_September_2024.pdf) for the per-hour interpretation and the difference from AHI. New unsupported units fail validation. Existing incompatible rows are excluded from summaries.

**Raw samples** reads the selected metric and date from the local store. Sleep lists original intervals intersecting the selected noon-to-noon bucket. Other samples use their start date. Apple Health percentage records can show fractions in the raw view. The chart converts the fraction to percent.

**Data Ingestion → Inventory unsupported XML types** scans a selected XML file without importing it. The list groups unrecognized Record identifiers by exported unit, sorted by count. No values are saved by this scan. Results apply to that file only.

## Statistics

**Lag & sensitivity** pairs X on day d with Y on d plus a signed offset from −14 to +14. Both dates must be in the displayed period. For exercise followed by next-morning sleep, select exercise, sleep and +1. Compare with zero. Missing dates stay missing. The analysis never shifts by the number of observed rows.

Use **Omit one X date** to remove a single pair from the comparison. The display retains the unmodified r and count, alongside the remaining count, revised r and difference. No stored samples are deleted. Check whether the conclusion depends on one point.

The approximate 95% Fisher interval applies to the full valid pair set when n exceeds three and |r| is below one. Transform with atanh, add and subtract 1.959964 divided by the square root of n minus three, then apply tanh. The interval assumes independent pairs and approximate bivariate normality. Serial correlation, selection effects and many comparisons weaken inference.

**7-day mean** draws a white dashed line for a complete trailing week ending on the chart day. A missing day breaks the average. Earlier stored observations can contribute to the first visible week. The line summarizes daily values with equal weight per day. It excludes FAKE cards.

## CPAP import

Obtain a nightly summary from your device software. Prepare a UTF-8 CSV with one local date per row and this exact header.

```csv
date,usage_h,ahi_events_h,pressure_cmH2O,leak_L_min
```

Use YYYY-MM-DD dates, decimal points, hours from zero through 24, nonnegative finite values and unique dates. Keep a consistent pressure and leak statistic across nights. Do not fill missing measurements with invented zeros. The importer requires all four fields. A proprietary device archive, PDF or raw SD card requires conversion outside this importer.

In **CPAP Performance**, choose **Import CPAP CSV**. Confirm replacement only after checking the file. This replaces the previous CPAP series. Keep the source CSV for recovery. The CPAP dashboard ends at its own latest date. Overview filters CPAP to the Apple Health window. Empty CPAP charts stay blank until a CSV is imported. CPAP data, note text and copied reference intervals use local app preferences. They are independent of the temporary XML test session.

The myAir screenshot study counts calendar days back from the last date in its file, not the number of screenshots. Missing nights remain absent. A missing mask-seal word is displayed as Unknown (not recorded); the recorded seal points remain unchanged.

## Interactions and personal context

- **3D selection** uses the current camera to project normalized inputs onto the screen. A click selects the nearest projected marker within 16 points on a dated Metal cloud. Rotate if two markers overlap. The displayed values use their original units. The terrain and ECG strips do not encode a calendar day per vertex.
- **ECG Studio context** filters user-labelled Resting, Post-exercise and Unlabelled recordings. Labels are separate from the Watch classification and persist locally by recording key. No context is inferred.
- **ECG Studio → Align candidate R peaks** takes the absolute difference from a moving baseline, finds local maxima above the recording’s 95th percentile of excursion strength, and keeps the stronger nearby candidate within 150 samples. Each eligible segment covers ±128 samples, or ±250 ms. The overlay subsamples every fourth value. Peaks near the ends are excluded. This is an experimental alignment aid. Motion, inversion and broad complexes can cause false or missed detections. No rhythm classification is performed.
- **Lab Biomarkers → Lab reference interval** appears on saved results. Select the result and copy the lab’s text, including one-sided limits. It is keyed by analyte, unit and timestamp. It is not inferred or converted. Changing those identifiers requires re-entry. Clear the text and save to remove it.
- **Calendar notes** attaches text to a local date. Save the note, then inspect the yellow rule on recorded individual trends for that day. Choose the date to read its note. A note cannot create an observation. Clear and save to remove.
- **Daily records** keeps full calendar dates and unit headers. Scroll horizontally in narrower windows.

The private illustrated walkthrough is kept locally with its source screenshots. No personal measurements or screenshots are required for this guide.
