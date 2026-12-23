# Reference screenshot → production screen owner map

Source: `~/Downloads/Cladiron-iPhone-v3/{Light,Dark}/` (93 states each). The Markdown
`Cladiron-iPhone-v3.md` is the change specification; P76–P93 take precedence for the
changed components. Every state is owned by a shipped SwiftUI view (not a mockup).
Catalog screens (121 from `MainActor-Audit.csv` C rows) map through
`Cadence/Cadence/App/PhoneScreenshotCatalog.swift`.

| Ref IDs | Reference state | Production owner(s) | Catalog / launch state |
|---|---|---|---|
| P01–P06 | Clear morning, storms nearby, history-only, scheduled run, why suggestion, resume-first | `HomeView`, `HomeCoachSaysCard`, `CoachSaysDetailSheet`, `RootTabView` | `HomeView`, `CoachSaysDetailSheet`, `RootTabView` (deterministic clock/weather/history fixtures) |
| P07 | Calendar | `CalendarView` (+ agenda/edit sheets) | `CalendarView` |
| P08 | Progress | `ProgressView` / `AdaptiveProgressRoot` | `AdaptiveProgressRoot`, `TrainingProgressView` |
| P09 | Find | `FindExercisesView` / `ExercisePickerView` | `FindExercisesView` |
| P10 | Routine preview | `RoutineDetailView`, `WorkoutPlanEditor` (leading exercise photos) | `RoutineDetailView`, `WorkoutPlanEditor` |
| P11 | Exercise guide | `ExerciseDetailView` | `ExerciseDetailView` |
| P12 | Planned muscles | `WorkoutPlanEditor`, `RoutineMuscleCoverageView` | `WorkoutPlanEditor` |
| P13–P30 | Strength logging states (draft, reps, rest, history, edit, swap, summary, partners) | `SessionView` + `ExerciseCardView*`, `InlineSetEditorView`, `ExercisePhotoRow`, `MuscleCoverageDiagram`, `WorkoutSummaryView` | `SessionView`, `AdaptiveSessionRoot`, `InlineSetEditorView`, `SessionInlineEditorSheet`, `WorkoutSummaryView` |
| P31 | Recorded pulse | `WorkoutSummaryView` | `WorkoutSummaryView` |
| P32 | History | `HistoryView` | `HistoryView` |
| P33 | Trained muscles | `ProgressMuscleCoverageView`, `HomeMuscleDetailSheet` | `MuscleCoverageFullListView`, `HomeMuscleDetailSheet` |
| P34–P42 | Cardio modes, run setup/live/intervals, boxing, yoga routine/hold/asana | `CardioModeSelectionView`, `TimerCardioSetupView`, `OutdoorCardioView`, `RecordCardioView`, `IntervalView`, `YogaHomeView`, `YogaRoutinePlayerView` | Matching catalog entries |
| P43 | First launch | `HomeView` first-use presentation | `RootTabView` / `HomeView` |
| P44 | Weather preference | `SettingsCoachInsightsView` | `SettingsCoachInsightsView` |
| P45 | After a workout | `HomeView` just-saved presentation, `WorkoutSummaryView` | `RootTabView` / `HomeView` |
| P46 | All activities | `HomeWorkoutStartControls` (sheet) | `HomeView` (sheet) |
| P47 | Routines | `QuickLiftRoutineView` | `QuickLiftRoutineView` |
| P48 | Run protocols | `IntervalPickerView` / `IntervalSetupView` | `IntervalPickerView`, `IntervalSetupView` |
| P49–P60 | Picker, find curl, add, suggested, actions, swap/replace, plate math, return-to-draft | `ExercisePickerView*`, `SuggestExerciseView`, `ExerciseSwapView`, `PlateMathSheet`, `PlateInventorySheet`, `SessionView` | Matching catalog entries |
| P61–P66 | Plate math / inventory / exact miss / kg | `PlateMathSheet`, `PlateInventorySheet`, `SessionView` | `PlateMathSheet` state in `SessionView` |
| P67–P75 | Partner roster, order, turn, scope, override | `SessionView+Partners`, `PartnerPalette`, `WorkoutPlanPartnerSection`, partner sheets | `SessionView` partner states |
| P76–P78 | Today loading, local plan ready, weather arrives | `HomeView`, `HomeCoachSaysCard`, `HomeView+DashboardContent.swift` (stable slots) | `HomeView` with delayed history/weather fixture |
| P79 | Workout plan leading thumbnails | `WorkoutPlanEditor` → `CompactExerciseRow` → `ExerciseThumbnail` | `WorkoutPlanEditor` |
| P80 | Collapsed workout with retained photo | `SessionView` → `ExerciseCardView.headerRow` | `SessionView` |
| P81 | Completed and pending rows with photos | `SessionView`, `WorkoutPlanExerciseSection`, `ExerciseCardView` | `SessionView` / `WorkoutPlanEditor` |
| P82–P84 | Expanded Bench Press / Overhead Press / Barbell Row | `ExerciseCardView`, `ExercisePhotoRow`, `ExerciseMuscleCoverageMiniView` (`MuscleCoverageDiagram`) | `SessionView`, `AdaptiveSessionRoot` |
| P85–P86 | Partner form view / partner set history | `SessionView` expanded partner rows, `ExercisePhotoRow`, `ExerciseCardView` | `SessionView` partner states |
| P87 | Recommendation offline | `HomeCoachSaysCard` (unavailable/offline conditions line) | `HomeView` |
| P88–P93 | Clear weather, storms, weather disabled, Why a walk, useful lift, goals met | `HomeView`, `HomeCoachSaysCard`, `CoachSaysDetailSheet`, `HomeView+Recommendation*` | `HomeView`, `CoachSaysDetailSheet` with injected P88–P93 fixtures |

## Current repo coverage notes

- The 141-entry `PhoneScreenshotCatalog` is the full-interface source catalog. The
  original 121 v3 entries are joined by the 20 redesigned iPhone/iPad surfaces
  added in redesign Phase 6 (`StrengthStartView`, the strength set-flow sheets and
  surfaces, `ThisWeekDetailView`, `WhyWorkoutView`, the Cardio start/HR connect
  surfaces, `YogaStartView`, and `PlatesAndBarSettingsView`).
- The 93 P states are the design walkthrough states; several share a single screen
  owner with injected data/state. P76–P93 are the primary v3 visual gates and are
  specified in the implementation ledger.
- Runtime `simctl` full-inventory capture was regenerated on GitHub Actions
  macOS simulators on 2026-12-20 (App Screenshots runs 50568680706 for iPhone,
  50568682909 for iPad and 50566828437 for Watch);
  the original 121 iPhone, 121 iPad and 114 Watch screens are published under
  `docs/assets/`. The redesigned screens are captured by the same catalog walk on
  the next App Screenshots run. Side-by-side audit results and remaining
  exact-fixture/physical-device limits are in
  `docs/implementation/visual-fidelity-evidence.md`.
