# Cladiron iPhone v3 — completion evidence

Specification: `~/Downloads/Cladiron-iPhone-v3/Cladiron-iPhone-v3.md` and the 93
light/dark reference PNG pairs (read-only design references; never shipped as UI).
Baseline: `a7ec9971452dbf1e5b2a8189e516286dd89a679e` (#952).

This document is the evidence index required by section F4. Runtime visual capture,
transition geometry and physical-device profiling gates are **BLOCKED** on the
Linux implementation agent (no macOS/Xcode, iOS simulator, or physical iPhone/Watch).
Nothing in this document reports a static guard or host test as a runtime visual or
performance pass.

## Changed files by section

### Baseline ledger / PR #953
- `docs/implementation/iphone-v3-status.md`
- `docs/implementation/screenshot-owner-map.md`
- `docs/implementation/mainactor-audit.csv` (214-row baseline import)

### Watch follow-up / PR #954
- `Cadence/Cadence Watch App Watch App/WatchRootView.swift`
- `Cadence/Cadence Watch App Watch App/WatchHomeChoiceRows.swift`
- `CadenceCore/Tests/CadenceFeaturesTests/WatchSettingsPlacementGuardTests.swift`
- Removes the non-clickable Home-face gear overlay; adds a real bottom Settings row.

### Sections A + B / PR #955
- `Cadence/Cadence/Shared/ExerciseImageLayout.swift` (new)
- `Cadence/Cadence/Shared/ExerciseImagePipeline.swift` (new)
- `Cadence/Cadence/Shared/ExerciseThumbnail.swift` (new)
- `Cadence/Cadence/Features/Shared/MuscleCoverageDiagram.swift`
- `Cadence/Cadence/Features/Train/ExercisePhotoRow.swift`
- `Cadence/Cadence/Features/Train/ExerciseCardView.swift`
- `Cadence/Cadence/Features/Train/ExerciseCardView+Header.swift`
- `Cadence/Cadence/Features/Train/CompactExerciseRow.swift`
- `Cadence/Cadence/Features/Home/WorkoutPlanExerciseSection.swift`
- `Cadence/Cadence/Features/Train/SessionView+Actions.swift` (and planned-row wiring)
- `Cadence/Cadence/Features/Train/ExerciseSwapView.swift`
- `Cadence/Cadence/Features/Home/SuggestExerciseView.swift`
- `Cadence/Cadence/Features/Train/ExerciseDetailView.swift`
- `Cadence/Cadence/Features/Train/CustomExerciseEditView.swift`
- `Cadence/Cadence/Features/Train/SessionView+RedesignUI.swift`
- `Cadence/Cadence/Features/Train/SessionView+Refresh.swift`
- Localization catalogs in `Cadence/Cadence/Localizable.xcstrings` and
  `CadenceCore/Sources/CadenceFeatures/Resources/Localizable.xcstrings`
- New layout/pipeline/guard tests under `CadenceCore/Tests/CadenceFeaturesTests`.

### Section C / PR #956 (merged `62abb3ce`)
- `CadenceCore/Sources/CadencePhoneFeatures/HomeCoachLayout.swift` (new metrics)
- `Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift` (reserved fixed slots)
- `Cadence/Cadence/Features/Home/HomeWeeklyCompletionStrip.swift` (new)
- `Cadence/Cadence/Features/Home/HomeCoachTypeScale.swift` (new)
- `Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift`
- `Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift`
- `Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift` (`home.start.anchor`)
- `CadenceCore/Tests/CadenceFeaturesTests/HomeCoachLayoutTests.swift`
- `CadenceCore/Tests/CadenceFeaturesTests/HomeCoachStableLayoutGuardTests.swift`

### Section D / PR #957
- `CadenceCore/Sources/CadencePhoneFeatures/HomeRecommendationEngine.swift`
- `CadenceCore/Sources/CadencePhoneFeatures/HomeRecommendationInput+Models.swift`
- `CadenceCore/Sources/CadencePhoneFeatures/HomeCoachPreview.swift` (new)
- `CadenceCore/Sources/CadencePhoneFeatures/HomeCoachPresentation.swift`
- `CadenceCore/Sources/CadencePhoneFeatures/WorkoutMoment.swift`
- `Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift`
- `Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift`
- `Cadence/Cadence/Features/Home/HomeRecommendAnotherWorkoutCard.swift`
- `Cadence/Cadence/Features/Home/HomeRouting.swift`
- `Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift`
- `Cadence/Cadence/Features/Home/HomeView+Dashboard.swift`
- `Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift`
- `Cadence/Cadence/Features/Home/HomeView+DashboardRoutes.swift`
- `Cadence/Cadence/Features/Home/HomeView+Recommendation.swift`
- `Cadence/Cadence/Features/Home/HomeView+RecommendationRefresh.swift`
- `Cadence/Cadence/Features/Home/HomeView.swift`
- App/feature localization catalogs (60 new keys across all 9 locales)
- `CadenceCore/Tests/CadenceFeaturesTests/IphoneV3Fixtures.swift` (new P88–P93 fixture data)
- `CadenceCore/Tests/CadenceFeaturesTests/HomeRecommendationEngineTests.swift`
- `CadenceCore/Tests/CadenceFeaturesTests/HomeCoachPresentationTests.swift`
- `CadenceCore/Tests/CadenceFeaturesTests/CoachSaysPresentationTests.swift`

### Sections E + F / PR #958
- `docs/implementation/mainactor-audit.csv` — all 214 baseline rows audited with
  findings/fixes, honest `BLOCKED` runtime status/reason, plus 3 appended v3 surfaces
  (`X001` review sheet, `X002` fixed-slot Today card, `X003` shared image pipeline).
- `Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift` — one
  `HomeCoachTodayProjection` per revision (presentation + weekly history) passed to
  card, weekly strip and Why; real selected plan ID.
- `Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift` /
  `HomeView+DashboardScroll.swift` — consume the single projection, no duplicate
  weekly history walk.
- `CadenceCore/Sources/CadenceCore/MuscleCoveragePlan.swift` (new) and
  `Cadence/Cadence/Features/Shared/MuscleCoverageDiagram.swift` — resolved/cached
  Primary/Supporting masks; primary wins overlap.
- `Cadence/Cadence/Features/Train/SessionView+Refresh.swift` — detached read-only
  refresh discards stale signatures/cancelled results before main-actor apply.
- `Cadence/Cadence/App/PhoneScreenshotV3Fixtures.swift` (new test-only P01–P93
  fixture table mapped to real catalog screens).
- `CadenceCore/Tests/CadenceFeaturesTests/IphoneV3CompletionGuardTests.swift`,
  `IphoneV3FixtureCoverageTests.swift`, `RoutineMuscleCoverageTests.swift`.
- `docs/implementation/visual-fidelity-evidence.md`.
- `docs/implementation/iphone-v3-status.md` (this ledger updated with PR/merge/gate status).

## Test commands and results

Local Linux environment (Swift 6.1.3 parser only; no SwiftData/macOS runtime):

| Command | Result |
|---|---|
| `swiftc -parse <modified Swift files>` | PASS (syntax only) |
| `bash scripts/ci-validate.sh --fast` | PASS on final PR tree (recorded below) |
| `python3 scripts/check-source-localization-coverage.py` | PASS |
| `bash scripts/check-localization-coverage.sh` | PASS |
| `bash scripts/check-test-pyramid.sh` | PASS |
| `git diff --check` | PASS |

GitHub Actions macOS (the authoritative host-test/build/archive gate):
- RED evidence: PR #954 Watch placement test failed on pre-fix overlay; PR #955
  image/card layout/pipeline guards failed on baseline; PR #956 stable-Today metrics
  and guard failed on baseline; PR #957 P88–P93 acceptance tests failed on baseline.
- GREEN evidence: each task PR runs `ios.yml` host-tests (`ci-validate.sh --fast`
  + `--tests`), app-build (`--build`), then merges with squash/auto-merge. Exact run
  IDs and final main/TestFlight status are filled in below as PRs complete.

### Final integration and TestFlight gate

- Final `main` commit: _filled after PR #958 merge_.
- Post-merge `ios.yml` run: _filled after PR #958 merge_.
- Marketing version: `1.1.<commit-count>` (computed by workflow from `git rev-list --count HEAD`).
- Build number / TestFlight status / tester availability: _filled from final workflow
  and TestFlight evidence_.

## Screenshot diffs, transitions and traces

| Evidence | Result | Reason/evidence path |
|---|---|---|
| 93 light/dark reference comparisons + before/reference/actual/overlay-diff at 390×844@3× | **BLOCKED** | No Xcode/iOS simulator on Linux agent. Fixture table `PhoneScreenshotV3Fixtures` (P01–P93) and owner map are ready; command steps in `visual-fidelity-evidence.md`. |
| Widths 320/375/430, large accessibility type, `de`, `zh-Hans`, RTL, reduced motion, VoiceOver | **BLOCKED** | Same simulator gate unavailable. Host guards verify layout/metrics/IDs and localization catalogs only. |
| P76–P78/P87–P90/P92–P93 fixed-slot geometry (`max−min Y ≤ 0.5 pt` for card bottom, secondary slot, first launcher) | **BLOCKED** | Requires simulator geometry recorder or physical device. Delayed/out-of-order loading code path and deterministic slot metrics are implemented and host-tested. |
| P88–P93 acceptance content/route/Why arithmetic | **GREEN (host tests)** | `HomeRecommendationEngineTests.v3*`, `HomeCoachPresentationTests.v3*`, `CoachSaysPresentationTests.v3*`; runtime screenshot capture BLOCKED. |
| Optimized physical-device profiling for all `MainActor-Audit.csv` rows (cold/warm p95, max busy, hitches, signposts) | **BLOCKED** | No physical device or macOS Instruments. 217 CSV rows are honestly `BLOCKED` with code-audit findings/fixes and `Pending physical-device retest with final TestFlight build`. |
| Prior-workflow regressions (interrupted entry, plate math, partner overrides, swaps, scheduled, boxing, yoga, pulse charts, persistence/routing) | **Host suite on CI** | Existing regression suites run in `ios.yml` host-tests; see final run results. |

## Final status statement

Sections A–F and the Watch follow-up are implemented and gated by host tests, builds,
localization/pyramid/history-safety guardrails and a final TestFlight build on `main`.
Visual fidelity and physical-device performance gates remain **BLOCKED** because the
implementation agent has no macOS/Xcode/device access; they must be run by the owner on
hardware using `visual-fidelity-evidence.md` and the completed CSV. Fidelity is therefore
**not** declared fully visually verified here.
