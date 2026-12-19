# iPhone v3 visual-fidelity evidence and capture gate

Status: **BLOCKED for runtime capture on this agent.** The implementation work
completed on Linux has no Xcode, iOS simulator, or physical iPhone/Watch. No
static scan or generated mockup is reported as a runtime visual pass; reference
PNGs from `~/Downloads/Cladiron-iPhone-v3/{Dark,Light}` are never shipped as UI
assets.

## Reference matrix

- 93 dark-mode and 93 light-mode reference states (`P01`–`P93`), 390 × 844 pt at
  3×. State → production owner mapping: `docs/implementation/screenshot-owner-map.md`.
- Required v3 comparison gates: `P76` loading, `P77` local plan ready, `P78`
  weather arrives, `P79` workout plan leading photos, `P80` collapsed workout,
  `P81` completed and pending rows, `P82` Bench Press expanded, `P83` Overhead
  Press expanded, `P84` Barbell Row expanded, `P85` partner form view, `P86`
  partner set history, `P87` recommendation offline, `P88` clear weather,
  `P89` storms nearby, `P90` weather disabled, `P91` Why a walk, `P92` useful
  lift, `P93` goals already met.
- Required widths: 320, 375, 390, 430 pt; large accessibility Dynamic Type;
  German (`de`), Simplified Chinese (`zh-Hans`), RTL, Reduced Motion, VoiceOver.
- No reference has been declared matched. Each touched state's before/reference/
  actual/overlay comparison and `±2 pt` component / `0.5 pt` transition checks
  remain outstanding until a simulator or physical device capture is available.

## Deterministic fixture coverage

| IDs | Fixture / owner | Implementation entry point |
|---|---|---|
| P01–P06, P76–P78, P87–P93 | `HomeView`, `HomeCoachSaysCard`, `CoachSaysDetailSheet` | Injected clock, weather snapshot/cachedAt, weekly history, recommendation evidence (P88–P93 fixture values in `IphoneV3Fixtures` + tests) |
| P07–P09, P32–P35 | `CalendarView`, `ProgressView`, `FindExercisesView`, `HistoryView`, muscle views | Existing 121-entry `PhoneScreenshotCatalog` screens |
| P10, P52, P54, P79–P81 | `WorkoutPlanEditor` → `CompactExerciseRow` / `WorkoutPlanExerciseSection`, `SessionView` collapsed/planned rows, `RoutineDetailView`, `ExerciseSwapView`, `SuggestExerciseView` | Shared `ExerciseThumbnail` + `ExerciseImagePipeline`; deterministic cold/warm/custom/missing fixtures |
| P11–P30, P82–P86 | `ExerciseDetailView`, `SessionView`, `ExerciseCardView`, `ExercisePhotoRow`, `ExerciseMuscleCoverageMiniView`, `WorkoutSummaryView` | Expanded order + two-photo pair + Primary/Supporting band; partner/rest/keyboard states |
| P31, P36–P51, P53–P75 | Cardio/intervals/boxing/yoga/partner/plate-math flows | Existing catalog screens and launch states |

## Capture commands (run on a supported macOS/Xcode host)

1. Build and seed the deterministic catalog fixture:
   - `xcodebuild` build of scheme `Cadence` with `-CadenceScreenshotCatalog`
     (full 121-screen catalog) or `-CadenceScreenshotScreen <ViewName>` for a
     single owner.
   - For P88–P93 use the deterministic Friday 09:41 fixtures; no network or
     production account data is required.
2. Capture light and dark frames at 390 × 844 pt @3×, then 320/375/430 pt,
   Dynamic Type accessibility, `de`, `zh-Hans`, RTL, Reduced Motion and
   VoiceOver runs.
3. For every touched state save before/reference/actual and an overlay/diff.
   Mask only system time, variable sensor readings and native rendering
   differences; never mask photos, labels, recommendation copy, set values,
   tap targets or layout movement.
4. Verify equal image-slot counts/order, tap paths, no overlaps, no lost
   actions, and ±2 pt component bounds (0.5 pt transition rule for Today's card
   bottom, secondary slot and first launcher).
5. For MainActor profiling run optimized builds on the same physical device with
   SwiftUI, Time Profiler, Hangs and Animation Hitches + signposts; record cold/
   warm p95, max busy, hitches and layout delta in
   `docs/implementation/mainactor-audit.csv`. Mark each row PASS, FAIL or
   BLOCKED with evidence; never paste static findings as measurements.

## Outstanding evidence (explicitly BLOCKED)

- Simulator/device screenshots and side-by-side comparisons for all 93 states
  (especially P76–P93).
- Programmatic geometry delta (max−min Y ≤ 0.5 pt) for the Coach Says card
  bottom, secondary slot and first launcher while history/weather arrive late
  and out of order, including finger-down Strength activation.
- Physical-device optimized profiling for every `MainActor-Audit.csv` row and
  all before/after p95/hitch measurements.
- Watch Home face capture verifying the new bottom Settings row and removed
  gear overlay.
