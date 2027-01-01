# AI-LOG.md — PersonalHealthLab

Shared logbook for every AI (and human) working in this project.

## Rules

- **Read this file before editing anything in this project**, together with `AGENTS.md` and `README.md`.
- **Append an entry when you finish** (do not rewrite or delete earlier entries). Each entry records:
  - Date
  - AI name (or human name)
  - What you did
  - Files changed
  - What you verified, and how
  - Next steps / parked items
  - Do-not-touch notes for the next person
- **Never put health values, raw health data, metrics, secrets, credentials, or tokens in this log.** Describe work in general terms only. Tests and fixtures stay synthetic (see `AGENTS.md`).
- If something is unknown, write "unknown" — do not reconstruct or guess history.
- Back up before editing existing files, to `/Users/mac_mini/Backups/<name>-<date>/` (never inside the project/Workspace). No deletions, commits, or pushes unless Eddie explicitly asks.

---

## Entries

### 2026-12-29 — DaNigga / Muse

- **Did:** Created this `AI-LOG.md` as part of the AI-LOG rollout (one project only: PersonalHealthLab on the Mac mini), and appended the AI-LOG rule to the existing `AGENTS.md`. No code changes, no deletions, no commit/push, and no health data or metrics were read.
- **Prior history:** Unknown / not reconstructed, except the general description in `README.md`: a local macOS app that imports Apple Health exports into a local store and shows them in the Health Terminal; phases 1–2 are complete per README; tests use synthetic fixtures only.
- **Clean-start / health-index state:** Unknown — `README.md` does not document it, so it is marked unknown here rather than guessed.
- **Files changed:**
  - Created: `/Users/mac_mini/Developer/PersonalHealthLab/AI-LOG.md`
  - Edited (append only): `/Users/mac_mini/Developer/PersonalHealthLab/AGENTS.md`
  - Backup before editing: `/Users/mac_mini/Backups/PersonalHealthLab-2026-12-29/AGENTS.md`
- **Verified:** Read `AGENTS.md` and `README.md` before editing; confirmed no `AI-LOG.md` existed in the project root listing; backed up `AGENTS.md` to the path above (size matched the original); read back both `AI-LOG.md` and `AGENTS.md` after writing to confirm the new content is present.
- **Next / parked:** Nothing started. Future AIs: read this log first, then append your entry when you finish.
- **Do-not-touch:** `PersonalHealthLab_private`, raw health data / real exports, the local store, and the installed app copy — unless Eddie explicitly asks. Also follow `AGENTS.md`: never open/read/parse/copy/quote real exports, no real health values anywhere, no diagnosis or medical advice.

### 2026-12-29 — DaNigga / Muse (launcher organize)

- **Did:** Organized the three PersonalHealthLab doors on the Mac mini at Eddie's request. Renamed builder applet `~/Applications/Health Lab Launcher.app` → `~/Applications/PersonalHealthLab Dev Build.app` (not launched; it builds/replaces/imports). Moved duplicate symlink `~/Developer/_launchers/PersonalHealthLab.app` to Trash recoverably (`~/.Trash/PersonalHealthLab.app`). Updated name references in `Scripts/install-launcher`, `Scripts/build-and-launch` comment, and `~/Developer/_launchers/README.md`.
- **Files changed:** renamed applet above; edited those three reference files; appended this entry. Real app `~/Applications/PersonalHealthLab.app` untouched, not launched. Terminal wrappers kept: `personalhealthlab-app`, `personalhealthlab-build-and-launch`, `personalhealthlab-reset-test-data`.
- **Backup:** `/Users/mac_mini/Backups/PersonalHealthLab-2026-12-29-launcher-organize/` (applet copy, install-launcher, build-and-launch, _launchers README, AI-LOG, INVENTORY-before.txt). No health data/private copied or read.
- **Verified:** Applications listing shows `PersonalHealthLab.app` + `PersonalHealthLab Dev Build.app`, no `Health Lab Launcher.app`; `_launchers` no longer contains the duplicate link.
- **Next / parked:** Daily use = PersonalHealthLab.app only. Retire Dev Build applet once a proper signed install route replaces it. No commit/push.
- **Do-not-touch:** Do not launch Dev Build applet casually — it rebuilds, replaces installed app, and app rescans/imports on launch.

### 2026-12-29 — DaNigga / Muse (my-apps organize)

- **Did:** Created `~/Applications/my-apps/` on Mac mini (same as Air). Moved `PersonalHealthLab.app` (running, stayed running) and `PersonalHealthLab Dev Build.app` (not launched) into it. Updated paths in `Scripts/build-and-launch`, `Scripts/install-launcher`, `Scripts/launch-app`, `~/Developer/_launchers/README.md`.
- **Backup:** `/Users/mac_mini/Backups/my-apps-organize-2026-12-29/`
- **Verified:** Finder my-apps listing 4 built apps + README; PHL process still running after move. No health data read. No commit/push.
- **Next:** Dock icon may need re-pin from my-apps if broken.

### 2026-12-30 — dot / corrective maintenance

- **Did:** Owner requested defect fixes only, no new features. Corrected the myAir date filter to use calendar days and preserve gaps, and corrected the missing mask-seal label to show Unknown (not recorded) instead of inferring Adjust. Kept source labels, scores, stored values, existing functionality and data schema unchanged.
- **Files changed:** PersonalHealthLab/Views/MyAirStudy.swift, PersonalHealthLab/Views/LocalImports.swift, PersonalHealthLabTests/MyAirImportTests.swift, PersonalHealthLabTests/TrackATests.swift, README.md, Documentation/USER_GUIDE.md, Documentation/REVIEW_WORKFLOWS.md, Documentation/VISUAL_QA.md, Documentation/Developer/PROJECT_STATUS.md, Documentation/Developer/MASTER_PROJECT_PLAN.md, and this append-only AI log.
- **Verified:** Full isolated macOS arm64 unit run: 115 Swift Testing cases and 2 XCTest benchmarks passed; includes regression cases and synthetic SwiftData directory backup/restore. Build succeeded; signature verified and installed executable matched build byte for byte. App gracefully replaced and reopened. Connected owner's current Downloads export folder via application open URL; verified the saved bookmark and completed export fingerprints, with no dashboard refresh errors observed. ECG Studio window contents were not independently observable. No real export files or personal measurements were opened by the agent.
- **Cleanup:** Backed up edited files before changes per project rules. Following the owner's explicit request not to retain repair backups, after successful test/build/install and folder verification, moved only the temporary repair backup and replaced app from their active locations to Trash. No other backup, raw export or archive was moved or deleted. No commit or push.
- **Next / parked:** Full Phase 3–5 owner acceptance, external files/preferences restoration, and any feature work remain open; no new features authorized. Do not infer missing health observations or erase the personal store.

### 2026-12-30 — dot / ECG context separation

- **Did:** Owner explicitly requested separating resting and post-exercise recordings. Added context labels and group selector in the existing ECG Studio only. Unknown recordings default to Unlabelled. A confirmed bulk label is available when all unlabelled recordings were after exercise. Labels persist in local preferences by recording key; Watch classifications, original ECG files and waveform analysis are unchanged. No medical inference, automatic context classification, new services or data schema change.
- **Files changed:** PersonalHealthLab/Views/HealthTerminal.swift, PersonalHealthLabTests/AllDataTests.swift, README.md, Documentation/USER_GUIDE.md, Documentation/Developer/ARCHITECTURE.md, Documentation/Developer/PROJECT_STATUS.md, Documentation/REVIEW_WORKFLOWS.md, Documentation/VISUAL_QA.md and this append-only entry.
- **Verified:** Full isolated arm64 unit suite passed (116 Swift Testing cases plus 2 XCTest benchmarks). New test verifies filtering, persisted encoding, unknown defaults and reverting a context. Normal build passed; installed signature and executable identity verified; app relaunched in ECG Studio. Live UI interaction and personal context labels not independently verified or changed.
- **Cleanup:** Backed up project files before editing per project rules. Moved this task's replaced app and temporary backup to Trash after verification at owner's request; no existing archives or health data touched. No commit or push.
- **Next:** Owner can confirm the context for earlier recordings, then classify new resting readings. Full UI and acceptance review remain open.

### 2026-12-30 — dot / Personal Health Lab 2027

- **Did:** Owner authorized a clean 2027 research workflow with stronger native visual design and external AI support. Added Study as the first workspace, inclusive January 1 study cutoff and historical scope; scoped copies of daily snapshots, hourly maps, provenance, recording dates, CPAP, ECG, lab trends, inventory and Excel export. Full store and editable lab history are preserved. Disabled generated previews in study scope. Native Swift Charts review cards show observed-day coverage, actual latest dates, gap-aware traces, prior 28-day descriptive baseline with minimum observed-day evidence, and paired-day relationships. Existing Metal Explorer remains available. No clinical thresholds or new dependencies.
- **AI Analyst:** Produces a deterministic aggregate evidence packet on-device for explicit preview and clipboard handoff to the owner-selected ChatGPT or Claude browser. No API credentials, automatic external transfer, raw waveform export, diagnoses or treatment recommendations.
- **Branding:** Replaced the active DashboardLogo asset with the exact owner-supplied navy logo, converted to PNG via macOS sips; adjusted hero backdrop and workspace watermark contrast. The source image is unchanged.
- **Files changed:** Added Analytics/StudyReview.swift, Views/StudyDashboard.swift, PersonalHealthLabTests/StudyReviewTests.swift, PersonalHealthLabTests/StudyVisualTests.swift, PersonalHealthLabUITests/StudyDashboardUITests.swift. Updated App/AppState.swift, App/PersonalHealthLabApp.swift, Views/ContentView.swift, Views/HealthTerminal.swift, Views/LocalImports.swift, Views/MyAirStudy.swift, Views/AllHealthDataView.swift, Analytics/MetricCatalog.swift, Views/BiomarkerDashboard.swift, Views/BloodTestsView.swift, DashboardLogo image set, Scripts/launch-app, README and related user, architecture, status, chart, review and visual QA documentation. This log appended only.
- **Verified:** Full isolated arm64 suite: 120 Swift Testing cases and three XCTest cases passed, including study isolation and synthetic visual capture. Inspected populated and empty synthetic previews, corrected contrast/graph scaling and finalized brand asset. Dedicated synthetic UI test passed for scope switch, enabled/disabled report, preview and dismissal. Final branded visual render passed. Build succeeded, installed signature and executable identity verified, app opened only after final checks; saved Downloads bookmark and completed import fingerprints retained. No access to raw real exports or real measurements by the agent; no external AI data transfer. The real live chart contents were not independently inspected.
- **Cleanup:** Backup created before edits as required. At owner's request the temporary upgrade backup and replaced app were moved to Trash after verification; no unrelated backup, archive, health export or health store moved or erased. No commit/push.
- **Next:** Collect new study observations from January 1. Use All history to explore existing data; use Preview AI review to inspect and explicitly share summaries. Direct provider API integration remains optional and not configured.

### 2026-12-30 — dot / owner-approved release checkpoint

- **Did:** Owner tested the installed 2027 Study release and approved committing and pushing the existing project branch. Preserved the validated app; no new feature work or health data changes.
- **Release review:** Public source repository; staged code, synthetic tests, user and developer documentation, launcher scripts, active artwork, and this log only. Local repair copies and agent worktrees excluded. No real measurements, raw exports, stores, credentials or generated personal reports included.
- **Verification:** Previously passed 123 synthetic unit/visual tests and the focused UI interaction test; signed installed app verified and reopened. Owner reports the app is satisfactory.
- **Next / parked:** Collect the new study measurements; direct API integration remains optional.

### 2026-12-30 — dot / contextual AI Analyst

- **Did:** Owner authorized one analyst across the existing app workspaces. Added shared AI Analyst toolbar and shortcut, a deterministic workspace-specific evidence packet, and common review sheet. The selected scope and chart period apply; correlation and three-dimensional chart selections, ECG recording group/context, library definition, selected data type, and biomarker period inform applicable packets. Existing Accelerate statistics are reused on the background local task. Lab components remain separated by units; administrative views offer data availability/definitions rather than personal values.
- **AI boundary:** Only explicit preview and clipboard handoff; the user may open the selected provider in their browser and decide what to paste. No direct API configured, no credentials, automatic transfer, raw ECG waveform, logged symptom text, medical classification, or treatment recommendation. No health store, raw exports or user context labels modified.
- **Files changed:** Analytics/StudyReview.swift, new Analytics/WorkspaceAIReview.swift, Views/ContentView.swift, Views/StudyDashboard.swift, Views/HealthTerminal.swift, Views/BiomarkerDashboard.swift, Views/AllHealthDataView.swift, new Views/AIReviewSheet.swift, new PersonalHealthLabTests/WorkspaceAIReviewTests.swift, new PersonalHealthLabUITests/WorkspaceAIReviewUITests.swift, README, USER_GUIDE, ARCHITECTURE, PROJECT_STATUS, REVIEW_WORKFLOWS and VISUAL_QA; this append-only entry.
- **Verified:** Full synthetic arm64 suite passed (125 Swift Testing and three XCTest cases). Two focused UI tests passed, covering Study, ECG Studio and Correlation Matrix, opening the contextual review and provider buttons without sending data. Normal build succeeded; signed installed executable matched tested build. Reopened in ECG Studio, retaining existing scope and export bookmark. Personal live values were not read or transmitted by the agent.
- **Cleanup:** Backed up the existing files before edits, then moved only this upgrade's temporary backup and replaced app to Trash per owner's earlier request. No existing private data or other backup removed. No commit or push for this upgrade yet; awaiting owner testing and approval.

### 2026-12-30 — dot / dual-display Research Canvas

- **Did:** Owner requested an overall visual and workflow improvement after experimenting with a separate Metal Playground. Added a native Research Canvas companion window, sharing the main app's in-memory Apple Health snapshot, study scope, period and status. Added meaningful quick axis presets, three-way matched date evidence, coverage, selected-day readings, observed pair comparisons and shared contextual AI review. Separately sourced CPAP CSV and reviewed myAir series remain distinct. New higher mesh resolution choices fit geometry on a background task and discard stale results; observations are never generated or modified. Added a native Fill Display control and Study-home / toolbar entry points.
- **Files changed:** Added Analytics/ResearchCanvasEvidence.swift, Views/ResearchCanvas.swift, PersonalHealthLabTests/ResearchCanvasTests.swift and PersonalHealthLabUITests/ResearchCanvasUITests.swift. Updated App/AppState.swift, Views/ContentView.swift, Views/StudyDashboard.swift, Renderers/ExplorerPlot.swift, Renderers/MetalSurface.swift, README, USER_GUIDE, ARCHITECTURE, PROJECT_STATUS, REVIEW_WORKFLOWS, CHARTS_TECHNICAL_REPORT, VISUAL_QA and this log. Prior contextual AI changes remain in the working tree.
- **Verified:** Full isolated test run: 127 Swift Testing and three XCTest benchmark/visual cases passed; focused synthetic companion-window test passed. Inspected actual synthetic rendered Metal landscape and matched-day evidence; resolved native window sizing and cross-display UI automation issues. Normal build passed; signature and installed executable identity verified. Reopened actual Study and Research Canvas. Yabai was running; set only the main Study window floating and fitted it on the first display. Verified both windows occupy separate ultrawide displays, no global window manager settings changed. No personal raw exports or measurements opened by the agent and no external transmission.
- **Cleanup:** Backed up related existing files before edits; after verification moved only this temporary upgrade's backup and replaced app to Trash. Standalone playground was closed, not deleted. No commit or push for this upgrade yet; owner testing/approval pending.

### 2026-12-30 — dot / owner-approved Research Canvas release checkpoint

- **Did:** Owner reviewed the installed dual-display layout, reported it satisfactory and explicitly authorized committing and pushing both the contextual AI Analyst and Research Canvas upgrades. Finalized the related user and developer documentation and this log. No new app or data changes.
- **Verified:** Previous full synthetic suite (130 unit/benchmark/visual cases) and focused companion UI test passed; signed build installed and separate display placement verified. Yabai remains running. Reviewed the changes for source, synthetic tests and documentation only; no real health exports, data stores, secrets or personal reports included.
- **Next / parked:** Collect the 2027 baseline; use the app as installed. External AI handoff stays explicit; no provider API integration or sleep index implementation authorized here. Do not modify raw health data or the local store.

## 2027-01-01 — DaNigga (Muse) for Eddie — Phase 1 upgrade

- Did: quit Health Dashboard on the mini at Eddie's request. Implemented Doctor PDF + clinical ECG print/PDF (landscape pink grid 25 mm/s × 10 mm/mV, 1 mV calibration pulse, navy/gold cover, coverage, disclaimer footers, scoped export, symptoms opt-in, saved to app container + print panel), global date-range filter (presets/custom/drill/widen) on top of 2027 Study/All history for main analytical workspaces/ECG/daily table/Research Canvas/Doctor Report, dismissible disclaimer banner + Settings reset + short footer, sidebar data-inventory footer. No readiness formula, cloud Ask, Electron, purge, backup zip, or Environment page.
- Files: new `Analytics/GlobalDateRange.swift`, `Views/Disclaimer.swift`, `Views/DoctorReport.swift`, `PersonalHealthLabTests/Phase1UpgradeTests.swift`; edited `App/AppState.swift`, `Views/ContentView.swift`, `README.md`, `Documentation/USER_GUIDE.md`, `Documentation/Developer/PROJECT_STATUS.md`, this log. Scheme Run configuration set to Release in Xcode user scheme (not project file).
- Baseline: branch `claude/project-thread-hllqku`, clean except this work (Xcode Source Control). Backups in `~/Backups/PersonalHealthLab-2027-01-01-phase1/` including previous installed app. No commit/push.
- Verified: Analyze succeeded, no issues; PersonalHealthLabTests 133 passed (synthetic only); Release product single executable, no debug/preview dylib; installed to `~/Applications/my-apps/PersonalHealthLab.app` replacing Debug build (old copy in Trash + backup).
- Next/parked: readiness/index (Eddie's transparent formula after clean data), local Ask, validated backup zip, Environment page; extend global range into Therapy/Labs/Blood/All-Data; retire/relabel Dev Build applet so it does not reinstall Debug over Release (Eddie decision); backup keep-or-trash after verification.
- Do not touch: signing/entitlements/sandbox, real exports, health values in logs/tests/docs.

## 2027-01-01 — DaNigga (Muse) for Eddie — cleanup, commit and push

- Did: at Eddie's request, removed old files from the project folder recoverably to Trash: `Practice/Personal Health Lab Practice.app`, `Practice/Blood Tests/FAKE Lab Practice.OLD-shared-id.app`, and `Documentation/Archive/` (legacy generator, archived guides/history, duplicate CODEX_output). Updated README and PROJECT_STATUS references. Kept synthetic Practice PDF/XML, source, docs, tests, needed assets, and root `logo_UHD.png` (possible source asset, doubtful). Backups of edited docs in `~/Backups/PersonalHealthLab-2027-01-01-cleanup-commit/`.
- Verified: inventory of project folder; no health values/secrets/private/generated debug/backup/xcuserdata/DerivedData included in commit scope. Commit/push of Phase 1 + cleanup to existing branch at Eddie's explicit request; no force push.
- Next/parked: same as Phase 1 entry. Dev Build applet retire/relabel remains Eddie decision.
- Do not touch: signing/entitlements/sandbox, real exports, health values in logs/tests/docs.
