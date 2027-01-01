# Personal Health Lab
A practical user guide for the local macOS app

This app stores and charts measurements on this Mac. It does not diagnose, classify, or give medical advice. Metric text stays descriptive. Orange **FAKE** labels mean generated values for practice.

## Tips at a glance

| Tip | Why it helps |
| --- | --- |
| Check **Through**, the unit, and the source before reading a shape. | A folder name cannot prove the latest measurement arrived. |
| Use **ALL** when a short range looks empty. | **7D**, **30D**, **90D** and **1Y** end at the last recorded day in the store. |
| Treat a dash as missing, and a recorded **0** as a measured zero. | Empty cells are not zeros. |
| Hover a title or a plot for **Metric sources**. | Catalog text cannot prove which device recorded a day. |
| Click **Explain this graph** for counts and units on that plot. | Scatter plots and paired charts use shared dates only. |
| Turn **Terminal** off on Overview to see the proof charts. | The proof charts are a second view of the same store. |
| Keep original exports, reports and CSVs. | The app reads them. It does not keep a second copy of every file. |
| Practice with the FAKE files before using personal exports. | The temporary import window does not change the saved store. |

**Keyboard shortcuts.** ⌘1 Overview Terminal · ⌘2 Sleep & Recovery · ⌘3 Cardio & HRV · ⌘4 Correlation Matrix · ⌘5 Data Ingestion · ⌘I Metric Inspector · ⌘− / ⌘= text size · ⌘0 restore 100%.

## 00 / 2027 Study

The new first workspace is **2027 Study**, with the owner-supplied navy Giovannini Mare logo as its branded backdrop. Its persistent **Scope** selector defaults to January 1, 2027 onward. This is a view boundary, not a database reset. Before that date or until new records arrive, the study is correctly empty. Switch to **All history** for earlier exploratory readings and optional explicitly labeled FAKE practice previews; those previews are disabled in the actual study scope. The existing analytical workspaces, CPAP and ECG filters, biomarker trends and Excel daily table respect the selected scope. All Health Data filters by raw observation start; the sleep dashboard uses wake-day buckets. Blood Tests preserves the full editable record history while respecting Scope on its trend chart. Data Ingestion and Settings operate on the complete store.

The study cards show latest recorded value, observed-day mean and coverage from the selected study window. Each metric includes a trailing 28-day personal mean before its latest recorded day only when at least seven observed days are available; this describes measurements, not a clinical range. A missing day breaks a line; no generated value fills it. CSV therapy and myAir screenshot measurements remain separate; only actual reviewed myAir nights appear. The relationship panel reports shared-day count and displays exploratory r at 14 or more paired dates; the richer Correlation Matrix and Metal 3D Explorer are still available.

Choose **AI Analyst** in the toolbar (⌘⇧A) from any workspace, or **Preview AI review** on Study, to inspect a locally calculated evidence packet. Sleep, cardio, respiratory, training and therapy use relevant measured series; correlation and 3D use selected axes; ECG uses the chosen recording group and Watch label counts without raw waveforms or symptom text; lab and inventory reviews use scoped records, and administrative reviews omit measurement values. It contains aggregate health summaries, not raw ECG waveforms, source identifiers, or personal identifiers. Use **Copy report**, and if desired open ChatGPT or Claude and paste the packet yourself. No network request sends your measurements automatically. The packet is descriptive only and does not diagnose.

## 01 / Your first five minutes
**Start with one question.** Did the app receive my latest measurements? Open **Overview Terminal**, leave **Terminal** on, select **30D**, and look at the **Through** date. Compare it with the date of the latest supported measurement in your export. The folder name alone cannot answer this question.

1. Drag across the heart chart. Read the date and both values. HRV is in milliseconds. Resting heart rate is in beats per minute. Compare each line with its own earlier readings.
2. Try **7D**, then **ALL**. These ranges end at the last recorded day in the store. A short range can hide an older measurement. **90D** and **1Y** use the same end date.
3. Select a metric in the right-hand **Metric Registry**. The inspector summarizes the selected range. A dash means no observation for the selected day. Click **Latest** to return the cursor to the last day.
4. Use **−** or **+** in the toolbar to resize the dashboard in 10% steps. Click the percentage to restore **100%**. The range is 80–150%. Settings also has a stepper. At larger sizes, scroll sideways or hide the inspector with the right sidebar button.
5. Open the **Chart colors** menu to switch Ocean, Yellow, Red, Piano Black or Green. The **Chart explanations** button shows or hides the short inline hints.

**Example.** The FAKE Watch file records three invented days. Day two has HRV 50 ms and resting heart rate 61 bpm. After that file is imported, **Through** should match 3 January 2026 if those are the latest stored days. Drag to that date and confirm both units.

> A helpful rule: check the source, date and unit before interpreting a shape. A smooth curve can be an estimate. An orange FAKE label means the values were generated for testing.

## 02 / What survives a restart?
Think of a bookshelf, a summary card and a separate lab notebook. The bookshelf holds the original exports. The summary card can be rewritten from those books. The notebook holds the files you deliberately imported.

| Item | What the app keeps |
| --- | --- |
| Original exports | Your files stay in the selected folder. The dashboard reads them without editing them. |
| Local store | The SwiftData database. Connected exports and manual imports both land here. ECG samples are reread from the folder at launch. |
| Data Ingestion | Manual imports and batch history persist in the same local store as connected exports. |
| Preferences | Dashboard magnification, the study/history scope and the read-only folder bookmark normally survive relaunch. macOS can require you to reconnect a moved folder. |
| Temporary session | The in-memory database is discarded on Start over, Done or quit. The selected XML file remains on disk. |
| Viewing state | Expect the date range, cursor, camera position and selected workspace to reset. |
| Outside the store | CPAP CSV nights, calendar notes, `lab-order.json`, `myair-study.json` and ECG context labels stay until you clear them separately. |

**One source.** The Terminal and Data Ingestion read the same store. A manual import shows up in the Terminal within a few seconds. Turning **Terminal** off shows the proof charts.

**Backup.** Quit the app. Open **Settings → Reveal Store Folder**. Copy the containing folder with every companion file. Keep original exports, lab reports, CPAP CSVs, `lab-order.json` and `myair-study.json` as well. Calendar notes, lab intervals and ECG context labels live in preferences.

> Persistence is local. Keep a protected backup of the original exports. Disconnecting the folder stops future scans and leaves imported records in the store. It does not erase the database. To empty the store, use **Settings → Erase local store…**.

## 03 / Run a clean experiment
**Goal: prove that the importer recognizes duplicates without changing your saved records.** Use the supplied FAKE_Watch_6_records.xml. It contains three invented days, each with one HRV reading and one resting heart rate reading.

1. Open **Settings → Start empty test session…**. Check the orange **Temporary test • in memory** heading and **No imports yet**. The regular Data Ingestion screen saves imports across launches.
2. Choose **Import Apple Health export…** inside the temporary window. Select **FAKE_Watch_6_records.xml**. Let the import finish.
3. Check the history row against the table below. Click **View heart charts** and inspect the three points. Day two has an invented HRV of 50 ms and a resting heart rate of 61 bpm.
4. Choose **Import history** and import the same unchanged XML again. A new batch appears. Compare Imported and Dup.
5. Choose **Start over**. The history should be empty. Import the sample once more to reproduce the first result. **Done** closes the experiment.

| Trial | Read | Imported | Dup |
| --- | --- | --- | --- |
| First import | 6 | 6 | 0 |
| Same file again | 6 | 0 | 6 |
| After Start over | 6 | 6 | 0 |

**Example — reading the three FAKE days**

| Date | HRV | Resting HR |
| --- | --- | --- |
| 2026-01-01 | 44 ms | 64 bpm |
| 2026-01-02 | 50 ms | 61 bpm |
| 2026-01-03 | 46 ms | 63 bpm |

> Think of stamping tickets. The second pass sees six tickets that already carry a stamp. A clean session starts with a new stamp book. No personal files need to be deleted.

**Scope.** This exercise tests the manual importer. The main dashboard and its normal refresh can continue in the background. The test window does not wipe either saved store. To start the main dashboard from an empty store, use **Settings → Erase local store…**. Original export folders stay on disk.

## 04 / Add a new Apple Watch reading
The watch records a measurement. It must reach Apple Health and be included in an export that the Mac can read. This app watches local files. It has no live Watch connection.

1. Confirm the measurement is present in Apple Health, then create a fresh Health export on the iPhone. Transfer the archive privately to the Mac and unzip it.
2. Put the unzipped folder beside the earlier exports. Give it a unique name beginning with **apple_health_export_**. Keep export.xml directly inside it. Retain older folders if you want their history included.
3. Open the toolbar status menu and choose **Connect personal_health_data folder…** if needed. Select the parent folder containing all the exports.
4. Choose **Refresh now**, or wait for the next 60-second check while the application is open. Check **Through** and select **ALL**. Refresh only detects files already on this Mac.

Example folder layout

    personal_health_data/
      apple_health_export_2026_12_01/
        export.xml
      apple_health_export_2026_12_15/
        export.xml
        electrocardiograms/
          example.csv

**Example A — another HRV reading.** The dashboard recognizes the identifier. A new day can create a new point. Another reading on the same day can change its average. Repeated records from overlapping exports are deduplicated.

**Example B — a completely new type.** Suppose the watch adds a new measurement called Example Metric. Every Apple Health record type (identifiers beginning with HKQuantityTypeIdentifier, HKCategoryTypeIdentifier or HKDataType) is imported and listed in **All Health Data** with its record count, date range, a daily chart and the latest records. The Health Terminal also builds a daily series for every stored type. Named dashboards keep their primary charts and add a **More series** block for the matching extra types. Overview, Correlation and 3D Explorer can select any stored series. Records of any other kind are counted under **Unsupported**.

After an app update that adds record types, every export in the connected folder is imported once more. Records already stored are skipped, so nothing is counted twice.

**Start over from a new export.** For the 2027 research study, use Study scope instead of erasing the store. A new Apple Health export usually contains the full history still stored on the iPhone, not only readings from today. The dashboard’s first day is the earliest date in that export. Keep a backup of older folders if you still need them. Open **Settings → Erase local store…** and confirm. The app deletes imported records, saved lab results and import history, and disconnects the folder so an old `export.xml` is not imported again immediately. Put only the new unzipped folder in the parent directory, reconnect, then **Refresh now**. CPAP CSV nights, calendar notes, `lab-order.json`, `myair-study.json` and ECG context labels stay until you clear them separately.

| Current route | Supported examples |
| --- | --- |
| Terminal | Primary charts: Pulse, HRV, resting HR, oxygen saturation, respiration, sleep stages, breathing disturbances, exercise minutes, running power, VO₂ max, body mass and blood pressure. **More series** adds the other stored types on Sleep, Cardio, Respiratory, Training and Overview. Overview can also pick any stored series. Totals such as steps and energy use the same largest-source rule as All Health Data. |
| Manual XML import | Heart rate, resting HR, HRV, respiration, oxygen saturation, sleep, VO₂ max, sleeping breathing disturbances and sleeping wrist temperature. |
| All Health Data | Every Apple Health record type in the store: steps, energy, distance, walking metrics, stand hours, audio exposure and the rest. Totals (steps, energy, distance, time) are summed per source and the largest source is shown, because iPhone and Watch often record the same steps. Other quantities show the daily mean. Category types show entries per day; idle stand hours are not counted. |
| ECG Studio | The supplied Apple Health 512 Hz, µV CSV format, in the electrocardiograms subfolder. Each recording shows the label the Apple Watch ECG app wrote (for example Sinus Rhythm, High Heart Rate or Inconclusive) and any logged symptoms, with a count of each label. The app shows these labels unchanged and does not classify or interpret ECGs. |
| Recorded data | The CPAP CSV view charts imported nights only. Empty charts stay blank until you import a CSV. The separate myAir study labels each night by source and opens on recorded nights. Lab Biomarkers shows saved results; turn on **Show FAKE previews** to see labeled illustrations for missing tests. A missing-range trend stays blank. |

> Every stored type is listed in All Health Data and also appears on a Health Terminal dashboard. Sleeping wrist temperature is plotted under **More series** on Sleep & Recovery. A type with no days in the selected range stays hidden on that dashboard.

### Manual import and inventory

Open **Data Ingestion**. Choose **Import Apple Health export…** and select `export.xml`. The file is read in a streaming pass and is not copied. Watch **Read**, **Imported**, **Duplicates**, **Unsupported** and **Invalid**. **Cancel** stops a running import. **Copy summary** copies counts and timing only.

**Example — second import of the FAKE Watch file.** Read 6, Imported 0, Dup 6. The store already holds those six records.

Choose **Inventory types without curated charts…** to scan an XML file without importing it. The list groups identifiers that have no curated chart, with the exported unit and a count. Those types still appear in All Health Data after a real import. The scan saves nothing.

### All Health Data and Metric Library

**All Health Data.** Select a type in the table. The right pane shows the identifier, daily rule, unit, a chart for the current timeframe, sources and the latest records. A chart icon marks types that also appear on the named dashboards.

**Example.** Select a steps type, choose **ALL**, and read the daily rule. If the rule is a largest-source total, the day shows one source’s sum, not iPhone plus Watch added together. Choose **30D** if the chart says there are no values in this timeframe.

**Metric Library.** Select a catalog metric. ⌘I opens the Metric Inspector with definition, unit, sources, formula, limitations and the note that a clinical reference range is not set. Hover a row for catalog sources. A catalog entry describes the metric. It does not name the device that recorded a particular day.

## 05 / Read the graphs like an experiment

### Explain this graph

Click **Explain this graph** beside a plot. The app describes that plot using the current selection and computes its summary locally. Scroll inside the popover for longer explanations. Click **Done** to close it. The toolbar information button controls the short inline hints independently.

**Try this experiment.** In Sleep & Recovery, choose **30D**. Open the explanation for Sleep, then the one for Sleep × HRV. If sleep has 20 dates and only 14 also have HRV, the scatter plot uses 14 pairs. The two sleep averages can differ because they describe different sets of dates. Switch to **7D** and reopen each explanation to check the counts.

| Graph | What to check in the explanation |
|---|---|
| Daily lines, bars and paired trends | Read each metric in its own unit. Compare the selected date with the observed range. A missing value differs from a recorded zero. The dashed seven-day line does not add observations to the summary. |
| Hourly pulse and sleep stages | Read hours down the column. Pulse colors and sleep-stage stripes encode different information. The number of stripes is an hourly count, not time asleep. |
| Daily intensity and coverage | Compare color within a row. Coverage counts dates with a value. A full bar does not imply continuous recording. |
| Scatter plots, matrix and terrain | Check the shared count alongside Pearson r. Select a matrix cell before opening the matrix explanation. The terrain includes mirrored cells and self-comparisons. Only the cells represent calculated pairings. |
| Data quality & analysis | Change the Y offset or omit a date and reopen the comparison. The explanation distinguishes all eligible pairs from those remaining. |
| 3D surfaces | Check all three axis units and the dates shared by all three series. Compare the mesh with **Points** to see where estimates extend beyond observations. |
| CPAP and myAir | Distinguish nightly measurements from score components. Use **Include FAKE nights** to test gaps. The myAir summary excludes generated nights even when an orange point is selected. A wholly synthetic session remains FAKE. |
| ECG Studio | The trace summarizes the visible voltage window. The 3D plot takes every eighth sample. The aligned overlay uses candidates from the full recording, so its count need not change when you zoom. |
| Blood Tests and Lab Biomarkers | Check the component, unit and collection date. A line joining visits gives no measurement between visits. FAKE demo indices have no medical units. |

The explanations use descriptive statistics. A pattern across dates does not establish cause. No graph data is sent to a remote service.

### Dashboard walkthrough

**Overview Terminal.** Drag across the heart lines to compare values on a selected day. The CPAP card reads daily CSV data when present and stays blank otherwise. In the hourly map, each column is a date and each row is a local hour. Color shows average pulse. The lower stripe marks the sleep stage with the most recorded time in that hour. Blank space means missing data. Use **Any stored series** to chart a type that is not one of the six primary Overview metrics. Types that do not belong to Sleep, Cardio, Respiratory or Training appear under **More series**. Turn **Bars** on to draw the second series as bars. Turn **7-day mean** on to draw a white dashed line for a complete trailing week.

**Sleep & Recovery, Cardio & HRV, Respiratory, Training & Recovery.** Compare the time series with a scatter plot or surface, then check the dated rows below. The primary charts stay in place. **More series** adds the other stored types for that page, such as wrist temperature on Sleep, walking metrics on Cardio, audio exposure on Respiratory, and steps or energy on Training. The dashboard uses daily means for many metrics, totals exercise minutes and merges overlapping sleep intervals. Sleep is grouped by local noon-to-noon periods. Cumulative types such as steps use the largest-source daily total. Manual heart charts can show individual observations instead.

**Example — 7-day mean.** Turn the switch on. The white dashed line appears only for a complete week of daily values. A missing day breaks the line. The inspector summary still uses the observed days, not the dashed line.

### Data quality, lag and notes

On a recorded dashboard, open **Data quality & analysis**.

1. **Coverage.** Each bar counts dates with a value. **Example.** 20 of 30 days displays 67%. 1 of 8 days displays 13%. The percentage counts days, not hours of recording.
2. **Lag & sensitivity.** Pair X on day d with Y on d plus an offset from −14 to +14. **Example.** For exercise followed by next-morning sleep, choose Exercise, Sleep and **+1**. Compare with offset 0. Missing dates stay missing.
3. **Omit one X date.** Remove one pair from the comparison. The display keeps the original r and n beside the remaining r, n and difference. No stored sample is deleted.
4. **Raw samples.** Pick a metric and a local day to list original observations before daily aggregation. Sleep lists intervals that intersect the noon-to-noon bucket.
5. **Calendar notes.** Pick a date, type a note, then **Save**. A yellow rule can mark that day on recorded trends. A note cannot create an observation. Clear the text and save to remove it.

### Research Canvas (second display)

Choose **Research Canvas** on the Study home or in the main toolbar (⌘⇧R) to open a companion on another connected display; on one display it opens as a separate native window. Use **Fill display** to fit the companion to its current display. If a tiling window manager overrides layout, float or fit the individual windows on their respective displays without changing the global manager configuration. Use quick presets or select any three different recorded measurements. The canvas shares the primary app's scope and timeframe, matched observations, and live import status; it has no independent database. A day is shown only when all three axis values exist. The evidence desk displays per-axis coverage, selected-day measurements and descriptive same-day pair counts. Use the existing Metal rotation, density and baseline controls, 2D plots, or higher mesh detail (48, 72 or 96 vertices per axis). More detail changes the estimated geometry, never adds observations. The separate AI review uses the chosen axes, scope and period, with explicit preview before sharing.

### 3D Explorer

Try **Sleep** on X, **HRV** on Y and **Resting HR** on Z, or choose any other stored series for each axis. Start with **Points**. One white square is a date with all three values. A day missing even one axis drops out of this comparison. The individual charts can still show it. In a **FAKE** session all points and summaries are simulated.

1. **Read the coordinates.** X and Y locate a day on the floor. Z is height. Follow the tick marks and the vertical color scale for units and limits. A tall peak may span only a few beats per minute. Each axis stretches independently. A constant metric sits in the middle of its axis.
2. **Change perspective.** Top looks down on X and Y. Front compares X with Z. Side compares Y with Z. Isometric shows all three. Drag to rotate and use Zoom for detail. An axis pointing directly at you disappears. Rotate if points overlap.
3. **Inspect a day.** Hover over a square for its date and values. Click to pin the orange point and date. Follow the same day in the inspector, daily charts, hourly map and records. **Play** steps through matched dates every 0.75 seconds. **Pause** holds the current day. Play again after the last day to restart.
4. **Check the evidence.** Surface and Wireframe use an inverse-distance estimate bounded by the observed Z range. Fading indicates distance from the nearest sample. **Density** adds a violet 12 × 12 grid on the floor. Brighter cells contain more matched days. Use Top for the clearest view. Neither cue measures statistical confidence.
5. **Compare with history.** **Baseline** marks the mean of available Z observations in the 28 calendar days before the last matched date. It uses Z alone, including observations outside the selected range. If unavailable or outside the displayed range, the label explains why no plane appears.
6. **Explain this graph** calculates ranges and means locally for the current axes and period. With at least four matches it subtracts the first half’s mean from the last half’s mean, omitting the middle day for odd counts. A positive difference means the later group averaged higher. It does not imply a steady trend or establish cause.

**Reset** restores the initial camera and Surface mode, stops playback and hides both overlays. It leaves your data and axis choices intact. On a Mac without Metal the fallback chart shows points only.

**Correlation Matrix.** Use the X and Y pickers to compare any two stored series, or select a cell in the six-series matrix (HRV, Sleep, Pulse, SpO₂, REM, Exercise). The number n counts dates with both measurements. Pearson r summarizes linear association from −1 to +1. It requires at least three paired dates and variation in both series. A dash is not a zero. Correlation does not establish cause. The matrix and terrain stay on those six series so the grid remains readable.

**ECG Studio.** Select **All**, **Unlabelled**, **Resting**, or **Post-exercise** to filter recordings. Pick a recording and set **Recording context** to Resting or Post-exercise; only you can identify the measurement conditions. If every currently unlabelled recording was taken after exercise, use **Mark unlabelled recordings post-exercise…** and confirm. Imported recordings start Unlabelled. Context persists on this Mac by the ECG timestamp and never changes the ECG file or Apple Watch's rhythm label. The group filter also scopes the Apple Watch label counts.

Pick a recording, move **Position**, adjust **Window**, and drag the trace to inspect time and voltage. The 3D view stacks one-second strips and uses every eighth sample. Use the 2D trace for individual samples. Open **Align candidate R peaks • full recording** only as an experimental overlay. Motion can create extra candidates. The app does not classify rhythm.

**CPAP Performance and Lab Biomarkers.** Practice rotation, selection and table reading. Use CPAP CSV for imported nightly measurements and myAir study for screenshot comparisons. Empty CPAP charts stay blank until a CSV is imported. Lab Biomarkers shows saved blood results. Turn on **Show FAKE previews** only if you want labeled illustrations for missing tests. Those illustrations never enter the saved records or the recorded-data correlation matrix.

> Small experiment: if HRV exists on Monday and Tuesday, but sleep exists only on Tuesday and Wednesday, the pair has just one shared date. Both charts can have two points while the correlation stays blank.

### CPAP CSV import

Prepare a UTF-8 CSV with this exact header and one local date per row.

```csv
date,usage_h,ahi_events_h,pressure_cmH2O,leak_L_min
2026-01-01,6.5,2.1,8.0,12.0
2026-01-02,7.0,1.8,8.0,11.5
```

Those two rows are invented practice values. Use YYYY-MM-DD dates, decimal points, hours from 0 through 24, nonnegative values and unique dates. Do not fill a missing night with a made-up zero.

In **CPAP Performance**, choose **Import CPAP CSV**. Confirm **Use CSV** only after checking the file. This replaces the previous CPAP series. Keep the source CSV. The CPAP dashboard ends at its own latest date. Overview filters CPAP to the Apple Health window.

### CPAP Performance → myAir study

This view appears when the app finds a local `myair-study.json` in Application Support. The file stays on this Mac. A fresh checkout opens the CSV dashboard until the first screenshot is saved.

**Add nights from screenshots.**

1. In **CPAP Performance**, choose **Import myAir screenshots…** and select up to 20 pictures of the myAir dashboard, one night each. Keep the date, the score rows and the pressure in the picture. Apple Vision reads them on this Mac.
2. Compare every number with its picture and correct any mistake. An orange note appears when the four point scores do not add up to the total.
3. Check the date. It is filled in only when myAir's own weekday and date are readable. If the date is covered or cropped, type the date myAir showed for that night as YYYY-MM-DD. Text typed over the picture is ignored.
4. Tick **Reviewed** on each correct night, then choose **Save reviewed nights**. A night whose date or nine values are already saved is blocked.

To fix a saved night, select it, choose **Delete night…** and import its screenshot again. FAKE nights based on it are removed too. The app stores the numbers and not the pictures, so keep the screenshots.

1. Choose **30D** to start. Each range ends on the last night in the study file. **ALL** includes the entire file. Ranges count calendar days, not screenshot rows; missing nights stay missing.
2. Leave **Include FAKE nights** off. That is the default. Mint diamonds are values transcribed from screenshots. Read the recorded count above the charts. An empty range means there were no screenshots for those dates. Try a longer range.
3. Select a mark or click a row below the charts. The vertical line, date, points summary and all nine readouts follow that night. A mask-seal word that was not recorded is shown as Unknown (not recorded), separate from the seal points. The table lists the newest night first. The graphs run from oldest to newest.
4. Turn **Include FAKE nights** on to practice with a continuous series. Orange dots represent generated nights. A selected FAKE night shows the date of the screenshot used to generate it. The switch keeps its setting across date ranges while the study remains open. Changing the range or filter resets the selection.

| Graph | What to read |
|---|---|
| myAir /100 | Sum of the four point scores below. Two equal totals can reflect different combinations. |
| Usage · hh:mm | Time using the device. The vertical scale uses decimal hours. For example, 4.5 hours reads 04:30. |
| Events/h | The event rate displayed by myAir. Compare the rate with its separate points card. |
| Pressure · cmH₂O | Pressure shown in the screenshot, in centimetres of water. |
| Mask on/off | Number of mask on/off cycles shown for the night. |
| Seal /20 | Points for mask seal. The screenshots omit leak flow, so the app cannot show litres per minute. |
| Usage /70 | Points awarded for usage, separate from hours of use. |
| Events /5 | Points awarded for the event rate. |
| Mask /5 | Points awarded for mask on/off cycles. |

**Night summary.** The box under the charts describes the selected night in fixed sentences: the score, where points were lost, and what myAir showed. With at least three other recorded nights in the range, it also compares the night with their average. **Week ending on this night** covers the seven calendar days up to the selected night, whatever range is chosen: how many nights were recorded, the average score, usage and events per hour, and the part that lost the most points. FAKE nights are never counted and have no summary. The text describes numbers. It does not explain causes or give medical advice.

**Try this exercise.** With FAKE nights hidden, click two recorded rows in turn. Compare the four points cards before looking at the total. Then enable FAKE nights and select an orange dot. Check the source date in the heading.

Generated values in this study vary by at most 10% from the closest screenshot. Small whole numbers can stay fixed because a one-unit change would exceed the limit. Switching to a different anchor can produce an abrupt step. These shapes demonstrate the interface and cannot establish a health trend. The study stays separate from CSV imports, Overview and recorded-data correlations.

## 06 / Blood tests and lab reports
**Blood Tests** holds your ordered tests and saved results. **Lab Biomarkers** reads the same saved results. Choose ALL to see the entire history. Drag a graph to inspect values, switch to Bars, or turn on Show FAKE previews. Each component and unit has its own series. Missing tests stay hidden until that switch is on; then they use an orange FAKE illustration without medical units. Saving a result replaces that test’s preview.

A request tells a lab what to measure. A report tells you what it measured. The date on the request is the order date. Use the actual specimen collection date when recording a result.

**Import a PDF or photo with Apple Vision**

1. Open **Blood Tests → Import PDF or photos…**. Select one or more local files, up to 20 pages total. Use an unlocked PDF, JPEG, PNG or HEIC. For a photo, keep the page flat, evenly lit and in focus.
2. Wait for the on-device scan. Switch between **Original** and **Vision text**, zoom in, and use the page picker to inspect every page. Check the patient identity before including any row. A test request without measurements is not a results report.
3. Match each draft to the correct ordered test. Check the **result**, **unit** and **collection date** directly against the original. Type dates as DD/MM/YYYY. A missing or ambiguous date needs manual verification. Use **Add missing result** to enter a row that Vision missed.
4. Enter separate components for multi-part tests. For example, keep total and direct bilirubin separate. Use the report’s spelling consistently. Never substitute the reference interval for a result. Do not convert a less-than or greater-than result to an exact number.
5. Check **Reviewed • include in save** for every result you want. Corrections clear the check. Look at the total selected across all pages, then click **Save reviewed results**. Unchecked rows are discarded. **Cancel** lets you discard all drafts without saving.

**Example with invented values.** If the report says 5,2 mmol/L but Vision suggests 52, change the value to 5,2 and confirm the unit before checking the row. Both comma and point mean a decimal separator. For a printed count of 150 000, enter 150000 without grouping marks.

The synthetic `FAKE_Blood_Tests_23.pdf` remains under `Practice/Blood Tests` for reference. Old Practice app bundles were removed from the project folder on 2027-01-01; do not import synthetic files into the real store.

**Duplicates and privacy.** Only one result per test component and collection day is allowed. Use Edit on an existing entry to correct it. Reports are processed locally. The app saves reviewed measurements, not the PDF, photo or extracted page text. Keep your original reports for verification.

**Enter a result manually**

1. Select **Blood Tests** in the sidebar. Search by the Portuguese test name or the eight-digit code. Turn on **Pending only** for tests with no recorded entries.
2. Choose a test. For a panel such as Hemograma completo or Bilirrubinas total e frações, enter each component separately using the exact component name printed on the report.
3. Select the collection date. Enter the numeric result and its unit exactly as reported. Use a decimal comma or point and omit thousands separators. Only exact, nonnegative numbers are supported. Leave qualified results such as <5 or >100 out of this numeric form.
4. Click **Save result**. Use **Edit** on the history row to correct it. The app permits one entry per test component per calendar day.
5. Select a component and unit under **Trend**. Drag across the chart to inspect the nearest recorded point. The chart covers collection dates in the selected Study scope, independently of the dashboard timeframe; the editable record history remains complete.

**Example.** If the same report lists three bilirubin components, save three entries using their separate component names. On the next report, use the same spellings and units to continue each series. The app keeps different units separate. It does not convert them.

**Reading the counter.** A panel counts as entered after its first component. Check the source report to confirm you entered every component. Pending means only that no value has been saved for this test. The separate cardiac exams disclosure lists requests, without assuming that the exams were performed.

**Local storage.** Reviewed and manually entered results are stored in SwiftData. The order list is stored separately in lab-order.json in the private app container. Keep both when migrating to another Mac. The temporary import exercise does not change the blood test history.

## 07 / Worked examples

These examples use invented numbers. They show how to operate the app.

**Example 1 — confirm a new export arrived.** Connect the parent folder. Choose **Refresh now**. Open Overview Terminal, select **ALL**, and read **Through**. If Through is older than the latest measurement you expected, open the unzipped folder and confirm `export.xml` sits directly inside `apple_health_export_…`. A ZIP file alone is not imported.

**Example 2 — a type that is stored but not on a primary chart.** Open **All Health Data** and select the type. Note the daily rule and unit. Then open Overview Terminal and choose the same name in **Any stored series**. If the named dashboard hides it, switch to **ALL**. A type with no days in the selected range stays hidden.

**Example 3 — shared dates.** Sleep exists on Tuesday and Wednesday. HRV exists on Monday and Tuesday. Sleep × HRV has one shared date. Pearson r stays blank until three paired dates exist and both series vary. Open **Explain this graph** and read n.

**Example 4 — steps from two sources.** iPhone and Watch can both record steps. All Health Data and the Training **More series** chart show the largest source for that day. They do not add the two sources together.

**Example 5 — copy a table to a spreadsheet.** Open the status menu, choose **Copy daily table for Excel**, and paste into an empty sheet. Each row is a date. Each column is a stored series with its unit. An empty cell means no observation.

**Example 6 — inspect one unusual day.** Drag to the date. Read the inspector value and unit. Open **Data quality & analysis → Raw samples** for that metric and day. Hover the plot for **Metric sources**. Compare the original observations with the daily mean or total.

## 08 / Troubleshooting and technical notes
| Symptom | First check |
| --- | --- |
| Old Through date | Confirm the new export contains a supported measurement and that export.xml is one folder below the connected parent. A ZIP alone is insufficient. |
| Refresh failed | Finish copying all files. Check that every matching folder contains a complete XML file and compatible ECG CSVs. Reconnect the folder and refresh. Records already imported stay in the store when an import fails. |
| A FAKE chart appears | A synthetic test session labels its seeded records FAKE. Lab Biomarkers shows FAKE illustrations only when **Show FAKE previews** is on. myAir shows FAKE nights only when **Include FAKE nights** is on. Import a daily CSV to fill empty CPAP charts. |
| Imported but no new point | Check Dup, Unsupported and Invalid. Check the time range: it ends at the last recorded day. |
| Controls seem crowded | Click the percentage to restore 100%, expand the window or use Settings. Keyboard shortcuts are ⌘−, ⌘= and ⌘0. |
| Folder asks to reconnect | macOS can drop a bookmark after a move. Choose **Connect personal_health_data folder…** again. Imported records stay in the store. |
| Database unavailable | Read the launch message. The screen says no health data was read. Quit and reopen after the store can be created. Restore the backed-up store folder if you have one. |

**Copy the daily table to Excel.** Open the toolbar status menu and choose **Copy daily table for Excel**, then paste into an empty sheet. Each row is a date and each column is a stored series with its unit, including types shown under **More series**. An empty cell means no observation, not zero. Decimals use your Mac's number format. The copy is one-way and changes nothing in the app. It goes to the clipboard because the app cannot write files you choose.

**For developers.** DashboardRefresh.swift scans the folder and calls AppleHealthXMLImporter. Analytics/StoreSnapshot.swift turns the store into daily series. HealthTerminal.swift controls chart selection and units. AppleHealthTypeMap.swift and MetricRegistry.swift list the supported types. The manual database uses SwiftData with CloudKit disabled.

**Adding a metric safely.** Identify the exact HealthKit identifier and units. Choose an aggregation appropriate to the measurement. Add normalization, deduplication and missing-data tests with synthetic fixtures. Update the relevant import paths, registry, display unit and chart. Reimport the original XML. Do not substitute a generated number for a recorded observation.

**Privacy.** Export archives, ECG files, screenshots and the local store can contain sensitive information. Keep them out of source control. The graphs are descriptive tools for exploring data, not a diagnosis.

## Where did a measurement come from?

Hold the pointer over a metric title or trend. The tooltip lists the source apps and devices recorded in Apple Health for that range. For example, SpO₂ can list Apple Watch if the export identifies it. Click the title, then drag across the graph to check the selected day in the inspector. A table cell also shows the source for its day.

Hover over Pearson r, a matrix cell or the 3D matched-days heading to see the inputs for shared dates. The Metric Library describes possible sources and the registered formula. A catalog entry alone cannot establish which device recorded a particular value.

FAKE previews have no physical recorder. Saved blood tests identify the local record. The current lab schema does not distinguish manual typing from OCR. The ECG source is the Lead I CSV.

### Hover directly on a graph

Move the pointer over the plot itself. The **Metric sources** card appears at the top right and leaves the chart available for dragging. On a 3D plot, try Surface, Wireframe and Points. The source stays the same across modes. Move away to dismiss the card.

Scatter axes fit the observed values and can start above zero. Check the tick labels before comparing two dashboards. A larger visual gap can reflect a narrower axis range.

[Data quality, statistics, CPAP import and annotations](REVIEW_WORKFLOWS.md)

## Doctor Report, global date range, disclaimer (2027-01-01)

- **Doctor Report** (toolbar): scoped PDF with navy/gold cover, data window, coverage, descriptive summary, laboratory results in range, and optionally the latest ECG in range as a landscape pink-grid strip at 25 mm/s × 10 mm/mV with a 1 mV calibration pulse. Logged ECG symptoms are excluded unless explicitly opted in. The PDF is saved in the app container (`Documents/DoctorReports`) and revealed in Finder; **Print…** uses the system print panel, which also offers Save as PDF. It never exports the whole database.
- **Global date range** (toolbar, beside Scope): All in scope, last 7/30/90/365 days, drill to last week/month, widen, or a custom From–Through range. It applies on top of the 2027 Study / All history scope in the main analytical workspaces, ECG, daily-table copy, Research Canvas snapshot, and Doctor Report.
- **Disclaimer**: a dismissible "Not a diagnosis" banner appears above workspaces; dismissing hides it everywhere, a short footer remains in the sidebar, and **Settings → Disclaimer → Show disclaimer banner again** resets it.
- The sidebar footer shows feed status, series/observed-day/ECG counts in the current scope+range.
