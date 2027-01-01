# Dashboard visual checks

Run these checks on macOS with a test store. Keep captures local. The 2026-12-18 review used running Xcode builds, AppKit window snapshots and a separate Metal framebuffer capture. Synthetic inputs exercised views without saving test records. These checks cover display and interaction. They do not validate clinical accuracy.

| Area | What to check | Review observation |
|---|---|---|
| Contextual AI Analyst | Open from a synthetic analytical workspace and change scope or selected axes | The preview names the workspace, scope and selected context; no data is sent automatically. |
| Research Canvas | Open on another display from a synthetic Study window | Check recorded points, matched count, independent rendering controls and shared scope; no duplicate store. |
| 2027 Study | Launch before study begins; switch history, then review AI preview with synthetic records | Study empty state is honest; charts use observed points and scoped dates; external sharing is manual. |
| Sleep reconciliation | Open Sleep & Recovery → Data quality & analysis | Coverage explains conflicts and the heatmap has a Conflict key. A separate automated test exercises overlapping intervals. |
| Respiratory units | Compare Coverage and Respiratory | The disturbance rate uses events/h and is distinguished from CPAP AHI. |
| Coverage | Compare the fraction and displayed percentage | Percentages now round to the nearest whole number. |
| CPAP | Inspect an empty CSV view and a synthetic CSV series | With no CSV, charts stay blank and the status reads No imported days. A synthetic CSV chart shows the imported nights. The fixture used the parser directly, bypassing the file picker and replacement confirmation. |
| myAir screenshot study | Use sparse synthetic dates and missing seal words | Ranges count calendar days; missing words read Unknown (not recorded). Check a known source word is preserved. |
| Raw samples | Inspect an oxygen reading | Percentages appear beside their XML fractions. |
| Lag | Open Lag & sensitivity | The axes and offset direction are visible. The one-day label is singular. |
| Sensitivity | Compare all pairs with one date omitted | The count drops by one and the app reports the change in correlation. |
| Confidence | Inspect the interval and its assumptions | The approximate Fisher interval and independence warning appear together. |
| Unsupported records | Scan a synthetic XML fixture | The inventory shows the unsupported identifier, unit and count. The fixture bypassed the file picker. |
| 3D samples | Click multiple points in 3D Explorer | The selected date and three values change. The Metal layer was captured independently of the window. |
| ECG context | Label synthetic readings and change group | Only assigned recordings appear in each group; Watch labels remain unchanged. |
| ECG | Expand candidate alignment | The overlay shows traces around a shared zero marker with a caution about alignment. |
| Lab intervals | Supply a synthetic series and expand the interval editor | The field displays the series unit and a Save control. Preview cards omit the editor. |
| Rolling averages | Toggle the 7-day mean | A dashed white line appears over a series with consecutive observations. |
| Tables | Scroll to daily records | Dates, headers and missing values are visible. |
| Calendar notes | Open the notes tab and display a synthetic note | The note and yellow marker appear on the selected date. The revised layout scrolled successfully. |

The review did not save lab intervals or notes to the personal store. Repeat save and relaunch checks in an isolated profile before relying on persistence. Temporary fixture and capture hooks are excluded from the installed build.
