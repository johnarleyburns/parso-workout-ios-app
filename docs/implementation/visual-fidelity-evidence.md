# v3 simulator screenshot evidence and side-by-side audit

Date: 2026-12-20. Captured on GitHub Actions macOS simulators (Xcode 27) with the
`App Screenshots` workflow and published under `docs/assets/`. Reference PNGs in
`~/Downloads/Cladiron-iPhone-v3/{Light,Dark}` remain read-only audit inputs and are
never committed or shipped as UI assets.

## Captured inventory

- **iPhone** — workflow run `50568680706` (`target=iphone`, `language=en`, `appearance=both`):
  121/121 `PhoneScreenshotCatalog` screens in light and dark under
  `docs/assets/{light,dark}/full/*.webp`, plus refreshed marketing captures and
  App Store screenshot sets.
- **iPad** — workflow run `50568682909` (`target=ipad`, same inputs):
  121/121 screens in light and dark under `docs/assets/ipad/{light,dark}/full/*.webp`.
- **Apple Watch** — workflow run `50566828437` (`target=watch`, same inputs):
  114/114 `WatchScreenshotScreen` cases in light and dark under
  `docs/assets/watch/{light,dark}/full/*.webp` (website Watch grid now lists all 114).
- All screenshots are real frames captured from the running simulator app; the
  catalogue captures are named 1:1 by SwiftUI source view type.

## Side-by-side audit against P01–P93

- Method: each reference PNG was paired with the shipped owner screen from
  `screenshot-owner-map.md`; light and dark actuals were inspected side by side.
  References are 1170×2532 (390×844 pt @3x); actuals are 1320×2868 (440×956 pt @3x
  on the selected iPhone simulator), so compare component placement and order rather
  than raw pixel equality. The generic catalogue seed does not recreate every
  reference weather/history/time fixture; state-content differences are noted and
  engine/presentation acceptance for P88–P93 remains guarded by the host tests.
- Component-level v3 findings (P76–P93):
  - `P77` / `P01` Today: Coach Says card, secondary This Week slot and 2×2 launch
    grid are present; field-feedback alignment fixes verified (see geometry section).
  - `P79` Workout plan: leading exercise thumbnails render after the serialized
    HEIC decoder fix.
  - `P82`–`P84` expanded exercise cards: two-column photo row renders real photos
    with muscles and saved sets beneath; `AdaptiveSessionRoot` now publishes READY.
  - `P88`–`P93`: deterministic fixtures and presentation tests remain the acceptance
    evidence for weather/goal logic; generic simulator captures show the same card
    slots without those exact weather values.

Result legend: `PASS` — the captured simulator frame verifies the v3 component
layout/order (fixture text may still differ and is noted); `STATE_DIFF` — the owner
screen was captured and its layout reviewed, but the reference's exact per-P
fixture/flow state is not recreated by the generic catalog seed (host tests cover
the deterministic fixture); `FAIL` — a required visible component is missing or
broken in the capture. No row is claimed as a pixel match.

Watch capture: 114/114 `WatchScreenshotScreen` cases in both appearances;
light and dark files are 416×496 and all non-blank (one dark pair,
`WatchCompletedRouteView`/`WatchMyWorkoutDestination`, renders the same completed
list frame in the catalog fixture). The Watch Home capture shows the top of the
list; the Settings row moved to the bottom is verified by its placement guard
test and `WatchSettingsView` capture rather than a scrolled Home frame.

| Ref | Reference state | Actual owner capture | Result | Notes |
|---|---|---|---|---|
| P01 | 01-Clear-morning.png | `HomeView` | STATE_DIFF | HomeView capture shows the v3 Coach Says card, This Week secondary slot, weather-off line and 2x2 launch grid; exact clear-weather walk fixture is not seeded in the generic catalog. |
| P02 | 02-Storms-nearby.png | `HomeView` | STATE_DIFF | HomeView capture shows the stable card slots/weather-off line; the storms-nearby indoor-ride fixture is host-tested, not recreated by the generic catalog seed. |
| P03 | 03-History-only.png | `HomeView` | STATE_DIFF | HomeView capture structure matches; history-only Easy ride fixture is not seeded (generic Treadmill run shown). |
| P04 | 04-Scheduled-run.png | `HomeView` | STATE_DIFF | HomeView capture structure matches; scheduled outdoor-run + indoor-alternative secondary slot is not seeded in the generic capture. |
| P05 | 05-Why-this-suggestion.png | `CoachSaysDetailSheet` | STATE_DIFF | CoachSaysDetailSheet capture shows the generic Coach says narrative sheet; the P05 structured Why-this-suggestion plan/weather/history cards are not seeded. |
| P06 | 06-Resume-first.png | `HomeView` | STATE_DIFF | HomeView capture structure matches; active resume-first primary slot is not seeded in the generic capture. |
| P07 | 07-Calendar.png | `CalendarView` | STATE_DIFF | CalendarView capture shows the month grid and no-planned-workouts agenda; reference agenda/date fixture is not recreated. |
| P08 | 08-Progress.png | `AdaptiveProgressRoot` | STATE_DIFF | AdaptiveProgressRoot capture shows the muscle map, weekly rings and 2-lifts list; reference fixture values differ. |
| P09 | 09-Find.png | `FindExercisesView` | STATE_DIFF | FindExercisesView capture shows search/filter chips and Recent rows with thumbnails; reference recent list/tab layout differs. |
| P10 | 10-Routine-preview.png | `RoutineDetailView` | STATE_DIFF | RoutineDetailView capture shows leading exercise thumbnails and start action for the seeded routine; reference Upper Strength fixture differs. |
| P11 | 11-Exercise-guide.png | `ExerciseDetailView` | STATE_DIFF | ExerciseDetailView capture shows Bench Press photo pair, instructions and muscle diagrams; copy/order differs from the reference three-step guide. |
| P12 | 12-Planned-muscles.png | `WorkoutPlanEditor` | STATE_DIFF | WorkoutPlanEditor capture shows leading thumbnails and Volume Summary; the reference standalone Planned muscles card is not shown in this catalog capture. |
| P13 | 13-Start-with-a-draft.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 13-Start-with-a-draft.png state fixture is not recreated by the generic catalog seed. |
| P14 | 14-Change-the-reps.png | `InlineSetEditorView` | STATE_DIFF | InlineSetEditorView capture renders the inline weight/reps/RPE editor with plate step chips and Log set; reference Edit-set header/save-row variant and values differ. |
| P15 | 15-See-the-result-at-rest.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 15-See-the-result-at-rest.png state fixture is not recreated by the generic catalog seed. |
| P16 | 16-Compare-to-set-one.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 16-Compare-to-set-one.png state fixture is not recreated by the generic catalog seed. |
| P17 | 17-Read-the-whole-list.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 17-Read-the-whole-list.png state fixture is not recreated by the generic catalog seed. |
| P18 | 18-Correct-a-saved-row.png | `SessionInlineEditorSheet` | STATE_DIFF | SessionInlineEditorSheet capture renders the saved-set editor variant with weight/reps/RPE and delete action; reference preset saved-row text/values differ. |
| P19 | 19-Move-to-overhead-press.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 19-Move-to-overhead-press.png state fixture is not recreated by the generic catalog seed. |
| P20 | 20-Review-during-training.png | `AdaptiveSessionRoot` | STATE_DIFF | Reference Workout log summary is not a separate catalog screen; nearest SessionView capture shows the active expanded card. |
| P21 | 21-Review-all-nine-sets.png | `AdaptiveSessionRoot` | STATE_DIFF | WorkoutSummaryView capture shows workout summary layout; reference all-nine-sets Table fixture is not seeded. |
| P22 | 22-Choose-the-order.png | `SessionView` | STATE_DIFF | Reference Training partners/Lifting order sheet is not recreated by the generic SessionView capture. |
| P23 | 23-Check-the-target.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 23-Check-the-target.png state fixture is not recreated by the generic catalog seed. |
| P24 | 24-Pass-the-phone.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 24-Pass-the-phone.png state fixture is not recreated by the generic catalog seed. |
| P25 | 25-Rest-after-both-sets.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 25-Rest-after-both-sets.png state fixture is not recreated by the generic catalog seed. |
| P26 | 26-Start-round-two.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 26-Start-round-two.png state fixture is not recreated by the generic catalog seed. |
| P27 | 27-Review-four-results.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 27-Review-four-results.png state fixture is not recreated by the generic catalog seed. |
| P28 | 28-Keep-all-five-rows.png | `AdaptiveSessionRoot` | STATE_DIFF | Nearest catalog owner capture verified for layout/photo rendering; reference 28-Keep-all-five-rows.png state fixture is not recreated by the generic catalog seed. |
| P29 | 29-Switch-exercises.png | `ExerciseSwapView` | STATE_DIFF | ExerciseSwapView capture shows the generic swap picker; Overhead Press replacement fixture is not seeded. |
| P30 | 30-Check-the-shared-log.png | `AdaptiveSessionRoot` | STATE_DIFF | Reference shared workout log with partner sets is not seeded; nearest SessionView capture shows the active card. |
| P31 | 31-Recorded-pulse.png | `WorkoutSummaryView` | STATE_DIFF | WorkoutSummaryView capture shows summary cards/volume/muscle coverage; reference recorded-pulse chart fixture is not seeded. |
| P32 | 32-History.png | `HistoryView` | STATE_DIFF | HistoryView capture shows grouped history cards with icons; reference December history entries differ. |
| P33 | 33-Trained-muscles.png | `MuscleCoverageFullListView` | STATE_DIFF | MuscleCoverageFullListView capture shows the focus muscle list; reference Upper Strength trained-muscles diagram/list states differ. |
| P34 | 34-Choose-a-mode.png | `CardioTypePickerView` | STATE_DIFF | CardioTypePickerView catalog capture is the sport picker; reference Run mode selection (Steady/Intervals/Personalized) is a separate sub-state. |
| P35 | 35-Run-setup.png | `CardioGoalSheet` | STATE_DIFF | CardioGoalSheet capture shows the Run goal setup sheet; reference Outdoor run session details sheet is a different sub-state. |
| P36 | 36-Live-run.png | `RecordCardioView` | STATE_DIFF | RecordCardioView capture shows a freshly recording Run screen; reference live outdoor-run pace ring fixture is not seeded. |
| P37 | 37-Run-intervals.png | `IntervalView` | STATE_DIFF | Reference Run intervals live screen is not recreated by the generic IntervalView capture. |
| P38 | 38-Boxing-setup.png | `TimerCardioSetupView` | STATE_DIFF | TimerCardioSetupView capture shows Run setup; reference Boxing setup state is a different setup flow. |
| P39 | 39-Boxing-rest.png | `IntervalView` | STATE_DIFF | Reference Boxing rest live screen is not recreated by the generic IntervalView capture. |
| P40 | 40-Routine.png | `YogaHomeView` | STATE_DIFF | YogaHomeView capture shows routines list; reference Morning Flow routine detail is a different screen/state. |
| P41 | 41-Active-hold.png | `YogaRoutinePlayerView` | PASS | YogaRoutinePlayerView capture matches the active hold layout: Mountain Pose/Tadasana title, pose photo, 0:41 timer, next Downward Dog, Pose guide and Pause controls. |
| P42 | 42-Asana-guide.png | `YogaPoseInfoView` | STATE_DIFF | YogaPoseInfoView capture shows the Mountain Pose with Hands in Prayer info sheet; reference Mountain Pose modifications/Resume state differs. |
| P43 | 43-First-launch.png | `RootTabView` | STATE_DIFF | RootTabView capture shows the seeded Today screen with tab bar; first-launch Browse-routines fixture is not seeded. |
| P44 | 44-Weather-preference.png | `SettingsCoachInsightsView` | PASS | SettingsCoachInsightsView capture matches the reference Coach preferences layout: Use local weather toggle, How suggestions work 1–3 and Insights links. |
| P45 | 45-After-a-workout.png | `WorkoutSummaryView` | STATE_DIFF | Reference after-workout Today state is not seeded; nearest HomeView capture shows the generic suggestion card. |
| P46 | 46-All-activities.png | `HomeView` | STATE_DIFF | Reference All activities sheet is not shown in the HomeView catalog capture; launch tile grid is present. |
| P47 | 47-Routines.png | `QuickLiftRoutineView` | STATE_DIFF | QuickLiftRoutineView catalog capture shows the text-only Strength routines page; Saved Workouts was removed. |
| P48 | 48-Run-protocols.png | `IntervalPickerView` | STATE_DIFF | IntervalPickerView capture shows protocol list and interval chart; reference Run intervals protocols screen structure is close but fixture/actions differ. |
| P49 | 49-Open-the-picker.png | `ExercisePickerView` | STATE_DIFF | Reference active-session picker sheet is not recreated by the ExercisePickerView catalog form. |
| P50 | 50-Find-Barbell-Curl.png | `FindExercisesView` | STATE_DIFF | FindExercisesView capture shows the generic Find screen; Barbell Curl query/results fixture is not seeded. |
| P51 | 51-Confirm-the-addition.png | `ExerciseDetailView` | STATE_DIFF | ExerciseDetailView capture shows Barbell Curl guide with photos/instructions/muscles; reference add-to-workout set controls differ. |
| P52 | 52-Check-the-new-lift.png | `RoutineDetailView` | STATE_DIFF | RoutineDetailView capture shows seeded 4-exercise routine with leading thumbnails; reference added-Barbell-Curl fixture differs. |
| P53 | 53-Review-a-suggestion.png | `SuggestExerciseView` | STATE_DIFF | SuggestExerciseView capture shows Coach’s pick detail; reference Lat Pulldown replacement suggestion is not seeded. |
| P54 | 54-Accept-the-suggestion.png | `WorkoutPlanEditor` | STATE_DIFF | WorkoutPlanEditor capture shows plan rows with leading photos and start controls; reference accepted-suggestion state and Planned muscles card differ. |
| P55 | 55-Open-exercise-actions.png | `SessionView` | STATE_DIFF | Reference expanded active card Action sheet is not recreated by the generic SessionView capture; expanded card photos/muscle band are visible. |
| P56 | 56-Compare-replacements.png | `ExerciseSwapView` | STATE_DIFF | ExerciseSwapView capture shows the generic swap browser; reference Bench Press replacement comparison fixture differs. |
| P57 | 57-Review-the-split.png | `RoutineDetailView` | STATE_DIFF | ExerciseSwapView capture does not recreate the reference Review swap keep/replace state. |
| P58 | 58-Check-the-replacement.png | `ExerciseSwapView` | STATE_DIFF | ExerciseSwapView capture does not recreate the reference Check-the-replacement active-session state. |
| P59 | 59-Inspect-both-positions.png | `AdaptiveSessionRoot` | STATE_DIFF | AdaptiveSessionRoot capture shows both exercise positions plus muscle band on the expanded Bench Press card; reference Inspect-both-positions action/setup differs. |
| P60 | 60-Return-to-your-draft.png | `WorkoutPlanEditor` | STATE_DIFF | Reference truncation keep-exercise sheet on WorkoutPlanEditor is not seeded; nearest plan capture differs. |
| P61 | 61-Open-Plate-math.png | `SessionView` | STATE_DIFF | Reference Edit weight plate-math inline sheet is not shown in the generic SessionView capture. |
| P62 | 62-Read-one-side.png | `SessionView` | STATE_DIFF | Reference Plate math one-side sheet is not shown in the generic SessionView capture. |
| P63 | 63-Verify-before-logging.png | `SessionView` | STATE_DIFF | Reference plate math verify-before-logging active set state is not seeded; nearest SessionView capture shows the active card. |
| P64 | 64-Set-the-equipment.png | `SessionView` | STATE_DIFF | Reference Bar and plates equipment sheet is not shown in the generic SessionView capture. |
| P65 | 65-Handle-an-exact-miss.png | `SessionView` | STATE_DIFF | Reference plate-math exact-miss sheet is not shown in the generic SessionView capture. |
| P66 | 66-Use-kilograms.png | `SessionView` | STATE_DIFF | Reference Plate math kilograms state is not shown in the generic SessionView capture. |
| P67 | 67-Choose-a-partner.png | `SessionView` | STATE_DIFF | Reference Add partner sheet is not shown in the generic SessionView capture. |
| P68 | 68-Create-a-new-person.png | `SessionView` | STATE_DIFF | Reference New partner form is not shown in the generic SessionView capture. |
| P69 | 69-Review-the-order.png | `SessionView` | STATE_DIFF | Reference Lifting order me-first state is not shown in the generic SessionView capture. |
| P70 | 70-Confirm-Alex-first.png | `SessionView` | STATE_DIFF | Reference Lifting order Alex-first state is not shown in the generic SessionView capture. |
| P71 | 71-Log-Alex-s-first-set.png | `SessionView` | STATE_DIFF | Reference partner Alex logging state is not seeded; nearest SessionView capture shows the generic active card. |
| P72 | 72-Hand-back-to-Me.png | `SessionView` | STATE_DIFF | Reference hand-back-to-Me partner state is not seeded; nearest SessionView capture shows the generic active card. |
| P73 | 73-Choose-the-scope.png | `SessionView` | STATE_DIFF | Reference Switch lifter action sheet is not shown in the generic SessionView capture. |
| P74 | 74-Switch-once.png | `SessionView` | STATE_DIFF | Reference Switch-once severe-partner state is not seeded; nearest SessionView capture differs. |
| P75 | 75-Change-future-rounds.png | `SessionView` | STATE_DIFF | Reference Change-future-rounds lifting order state is not seeded; nearest SessionView capture differs. |
| P76 | 76-Loading.png | `HomeView` | STATE_DIFF | Today loading skeleton state is not seeded in the catalog; loaded HomeView capture verifies the same reserved Coach Says/This Week/launch geometry. |
| P77 | 77-Local-plan-ready.png | `HomeView` | PASS | Simulator HomeView capture verifies the v3 Today layout: Coach Says primary card, reserved This Week secondary slot, 2x2 launch grid and aligned Start a workout/All activities header. Catalog fixture text is Treadmill run rather than reference Upper Strength; supporting Saved workouts row is below the fold. |
| P78 | 78-Weather-arrives.png | `HomeView` | STATE_DIFF | Weather-arrives fixture is not seeded; HomeView capture shows the reserved weather line as Weather off · Enable with unchanged card/launch positions. |
| P79 | 79-Workout-plan.png | `WorkoutPlanEditor` | PASS | WorkoutPlanEditor capture shows all three plan rows with real leading HEIC thumbnails after the decode fix, plus disclosure/ellipsis actions. Catalog uses Volume Summary instead of the reference Planned muscles card. |
| P80 | 80-Collapsed-workout.png | `SessionView` | STATE_DIFF | Reference collapsed workout list is not the catalog SessionView state; capture shows the expanded active Bench Press card with photo pair, muscle band and set rows. |
| P81 | 81-Completed-and-pending.png | `SessionView` | STATE_DIFF | Reference completed-and-pending collapsed rows are not seeded; capture shows completed/pending set rows inside the expanded card. |
| P82 | 82-Bench-Press.png | `AdaptiveSessionRoot` | PASS | AdaptiveSessionRoot capture verifies the v3 expanded card order: photo pair, Primary/Supporting muscle band, set rows and footer action all render from simulator (generic 80 kg fixture values vs reference 185 lb). |
| P83 | 83-Overhead-Press.png | `AdaptiveSessionRoot` | STATE_DIFF | AdaptiveSessionRoot capture is seeded to Bench Press; Overhead Press shoulders-primary state is not separately seeded. |
| P84 | 84-Barbell-Row.png | `AdaptiveSessionRoot` | STATE_DIFF | AdaptiveSessionRoot capture is seeded to Bench Press; Barbell Row lats/back state is not separately seeded. |
| P85 | 85-Partner-form-view.png | `AdaptiveSessionRoot` | STATE_DIFF | Partner form view state is not seeded in the catalog capture; expanded card layout/muscle band verified on Bench Press. |
| P86 | 86-Partner-set-history.png | `AdaptiveSessionRoot` | STATE_DIFF | Partner set history state is not seeded in the catalog capture; card order/photo band verified on Bench Press. |
| P87 | 87-Recommendation-offline.png | `HomeView` | STATE_DIFF | Offline recommendation fallback fixture is not seeded; HomeView capture shows the online Treadmill run state with stable slots. |
| P88 | 88-Clear-weather.png | `HomeView` | STATE_DIFF | Clear-weather 20-minute outdoor-walk fixture is host-tested (P88 acceptance tests); generic HomeView screenshot does not seed that evidence fixture. |
| P89 | 89-Storms-nearby.png | `HomeView` | STATE_DIFF | Storms indoor-cycling fixture is host-tested; generic HomeView capture shows a different seeded suggestion. |
| P90 | 90-Weather-disabled.png | `HomeView` | STATE_DIFF | Weather-disabled history-based indoor option is host-tested; generic HomeView capture shows Weather off · Enable but not the P90 history fixture. |
| P91 | 91-Why-a-walk.png | `CoachSaysDetailSheet` | STATE_DIFF | Why-a-walk detail sheet fixture is host-tested; CoachSaysDetailSheet catalog capture shows the generic Coach says narrative sheet. |
| P92 | 92-A-useful-lift.png | `HomeView` | STATE_DIFF | Barbell Row useful-lift fixture is host-tested; generic HomeView capture shows the seeded Treadmill run suggestion. |
| P93 | 93-Goals-already-met.png | `HomeView` | STATE_DIFF | Goals-already-met weekly-review fixture is host-tested; generic HomeView capture shows a different suggestion state. |

Summary: PASS 5, STATE_DIFF 88.

## Today alignment geometry (field feedback)

Measured from the published iPhone `HomeView` capture and the layout constants in
`HomeWorkoutStartControls`, `HomeObservationsBar`, `YogaHomeEntryCard` and
`HomeTodaySupportingSections`:

- `Start a workout` and `All activities` share the `cardInset` (16 pt) header padding,
  aligning the title with `This Week` and the trailing chevron with `Progress >`.
- Observations and Yoga use the same 24 pt `rowIconColumn` and 12 pt gap, so their
  icons/labels align at the card inner edge.
- All six launch tiles use the same 24 pt `rowIconColumn` and 12 pt gap as the
  Saved workouts row below, aligning tile icons and labels with that row.
- The iPhone Today frame shows the primary column; Saved workouts, Yoga and
  Observations sit below the fold in that frame. The two-column iPad `HomeView`
  capture (2064×2752) shows the supporting column and was measured directly:
  the launch-tile card starts at x=48 px (24 pt) with its 24 pt icon frame at
  x=80 px (16 pt inner inset), while the right-column `Saved workouts` card starts
  at x=804 px (402 pt) with its icon frame at x=836 px (16 pt inner inset); both
  columns place the label 12 pt after the 24 pt icon frame, matching the code
  constants and field-feedback alignment request.

## Responsive and localization coverage

- Captured inventory refreshed for English (`language=en`) at the simulator
  device width (iPhone 440 pt, iPad 1032 pt); reference geometry is 390×844 pt
  @3×, with required widths 320, 375, 390 and 430 pt covered by the layout policy
  tests and the 9-locale string-catalog guard.
- Existing German (`de`) and Simplified Chinese (`zh-Hans`) website assets remain
  the published locale captures; this run did not regenerate every locale. RTL,
  large accessibility Dynamic Type, Reduced Motion and VoiceOver remain covered by
  host/layout/accessibility guards rather than separate simulator frames in this
  run.

## Remaining limits

- Physical-device optimized profiling (SwiftUI/Time Profiler/Hangs/Animation
  Hitches) and exact 20-rep p95 measurements remain **BLOCKED** (no physical
  device/macOS Instruments on this Linux agent); simulator capture does not
  substitute for device profiling.
- Exact synthetic P-state fixtures (weather, time, history counts) are covered by
  deterministic host tests rather than one screenshot per P ID.
