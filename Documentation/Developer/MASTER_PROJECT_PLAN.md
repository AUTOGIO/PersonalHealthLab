# Master project plan

The source of record is *Personal Health Lab — Master Project Plan v1.5 (Open Visual & Interactive Edition)*. The checklist below uses the external plan and keeps the source document outside Git.

Work stops after each phase for review. The MVP gate is the end of Phase 5.

| Phase | Deliverable | Priority | Status (2026-12-18) |
| --- | --- | --- | --- |
| 0 | Read-only technical feasibility audit | Essential, approved | Done |
| 1 | Native macOS shell, SwiftData schema, MetricRegistry, SyntheticFixtures, tests | Essential | Done |
| 2 | Streaming Apple Health XML import, deduplication, batch insert, benchmarks | Essential | Done |
| 3 | AirMini manual entry, local Vision OCR, night-level sync | Essential | Not started |
| 4 | Accelerate math, baselines, and correlations with known-answer tests | Essential | Partly built |
| 5 | Health Intelligence Terminal, synchronized charts, viewport host, metric inspector | Essential, MVP gate | Partly built |
| 6 | Labs, blood pressure, body composition, lifestyle, history | Post-MVP | Partly built (labs) |
| 7 | On-device Foundation Models analyst over the math engine | Post-MVP | Not started |
| 8 | Optional Core ML / Create ML models | Optional | Not started |
| 9 | Tier 2–4 visuals: Chart3D surfaces, Metal, RealityKit | Optional | Partly built (Chart3D, Metal) |
| 10 | Optional cloud AI with explicit permission | Optional | Not started |
| 11 | Optional App Intents, Shortcuts, Visual Intelligence | Optional | Not started |

## Phase 3–5 acceptance review

Section 12 names each deliverable. The plan supplies a formal acceptance checklist only for Phase 0 (§12.2). The quotations below reproduce the roadmap deliverables. The unchecked items translate the referenced requirements into proposed verification steps. Record evidence, open gaps and the owner’s decision for each phase. A successful build alone leaves the gate open.

### Phase 3 — AirMini entry, OCR and sync

> ResMed AirMini structured manual entry + local `Vision` OCR importer + night-level synchronization

- [ ] Enter a night manually without an automated export. Review the inferred or entered year, date, usage, seal, events per hour, mask cycles, pressure and score components (§3.2).
- [ ] Parse a synthetic screenshot locally using Vision and Swift. Require review before saving to SwiftData. Reopen the record and confirm the original evidence and provenance are available (§§3.2, 5.1).
- [ ] Keep raw values separate from scores, usage separate from sleep, and recorded zero distinct from unavailable, no therapy, missing, invalid and unverified data (§§3.2, 5.1).
- [ ] Match therapy to sleep stages, overnight heart rate, HRV, respiration, oxygen and wrist temperature by night. Do not invent sub-night therapy timestamps (§6).

**Evidence and owner decision** — Pending review.

### Phase 4 — Statistics and baselines

> Deterministic `Accelerate` mathematical, baseline, and correlation engine with known-answer tests

- [ ] Verify deterministic Swift and Accelerate results against known answers using Double precision. Test counts, location, spread, percentiles, moving and exponential averages, rolling variability, deviations and change rates (§6).
- [ ] Test Pearson and Spearman correlations, matrices, lag direction, linear and multiple regression with missing and constant series (§6).
- [ ] Show variables, period, pair count, missing-data handling, alignment and limitations with each correlation. Avoid causal claims (§6).
- [ ] Version rolling personal baselines and distinguish them from clinical intervals. Verify Z-score, robust deviation and percentile flags (§6).

**Evidence and owner decision** — Pending review.

### Phase 5 — Terminal and MVP gate

> Bloomberg-inspired Health Intelligence Terminal with synchronized `Swift Charts`, pluggable viewport host, and Metric Inspector

- [ ] Check the native toolbar, date and dataset filters, renderer controls, search field and keyboard workspace navigation. Confirm analytical panels remain legible over the background (§§7.1–7.2).
- [ ] Verify two to four resizable panes with aligned time axes, trailing value axes, linked scrubbing, panning and sortable tables. Exercise the viewport host independently of later renderer expansion (§§7.2–7.4, 12).
- [ ] Check keyboard stepping, workspace and inspector shortcuts, and accessible chart feedback. Confirm observed points remain distinct from estimates and retain a usable 2D view (§7).
- [ ] Verify hover definitions and the inspector against the registry for each metric. Include units, source, formula where applicable, interpretation, baseline, reference context, limitations, references and validation status (§8).
- [ ] Demonstrate local backup and restoration using synthetic data. Attach unit, import benchmark, desktop UI and GPU profiling evidence (§10). Synthetic SwiftData directory backup and restore passed on 2026-12-30; preference and external-file restoration and the remaining acceptance evidence are not yet closed.
- [ ] Record the owner’s Phase 3–5 decisions before opening post-MVP work (§12).

**Evidence and owner decision** — Pending review.
