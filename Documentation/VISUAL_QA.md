# Dashboard visual checks

Run these checks on macOS with a test store. Keep captures local. The 2026-12-18 review used running Xcode builds, AppKit window snapshots and a separate Metal framebuffer capture. Synthetic inputs exercised views without saving test records. These checks cover display and interaction. They do not validate clinical accuracy.

| Area | What to check | Review observation |
|---|---|---|
| Sleep reconciliation | Open Sleep & Recovery → Data quality & analysis | Coverage explains conflicts and the heatmap has a Conflict key. A separate automated test exercises overlapping intervals. |
| Respiratory units | Compare Coverage and Respiratory | The disturbance rate uses events/h and is distinguished from CPAP AHI. |
| Coverage | Compare the fraction and displayed percentage | Percentages now round to the nearest whole number. |
| CPAP | Inspect preview and a synthetic CSV series | The preview has matching dates and the CSV chart shows three shared days. The fixture used the parser directly, bypassing the file picker and replacement confirmation. |
| Raw samples | Inspect an oxygen reading | Percentages appear beside their XML fractions. |
| Lag | Open Lag & sensitivity | The axes and offset direction are visible. The one-day label is singular. |
| Sensitivity | Compare all pairs with one date omitted | The count drops by one and the app reports the change in correlation. |
| Confidence | Inspect the interval and its assumptions | The approximate Fisher interval and independence warning appear together. |
| Unsupported records | Scan a synthetic XML fixture | The inventory shows the unsupported identifier, unit and count. The fixture bypassed the file picker. |
| 3D samples | Click multiple points in 3D Explorer | The selected date and three values change. The Metal layer was captured independently of the window. |
| ECG | Expand candidate alignment | The overlay shows traces around a shared zero marker with a caution about alignment. |
| Lab intervals | Supply a synthetic series and expand the interval editor | The field displays the series unit and a Save control. Preview cards omit the editor. |
| Rolling averages | Toggle the 7-day mean | A dashed white line appears over a series with consecutive observations. |
| Tables | Scroll to daily records | Dates, headers and missing values are visible. |
| Calendar notes | Open the notes tab and display a synthetic note | The note and yellow marker appear on the selected date. The revised layout scrolled successfully. |

The review did not save lab intervals or notes to the personal store. Repeat save and relaunch checks in an isolated profile before relying on persistence. Temporary fixture and capture hooks are excluded from the installed build.
