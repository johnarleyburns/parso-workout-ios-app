# Main-actor audit (2026-12-08)

Scope: every `@MainActor` occurrence in `Cadence/Cadence`,
`Cadence/Cadence Watch App Watch App`, and `CadenceCore/Sources`, plus
`Task { @MainActor in ... }` hops on the phone and Watch. The audit looked for
synchronous file I/O, JSON work, image decoding, SwiftData fetches/sorts over
unbounded collections, expensive formatting/grouping/regex, and timers that
republish UI state at high frequency.

## Changes in this batch

- **Home Coach says stopped building a second history digest on the main
  actor.** `HomeCoachSaysHistory` (12-week PR/trend scan) is removed. Home now
  supplies only the already-ranked `dashboard.suggestions` to the model.
- **Home no longer republishes a weekly session report.** The `.week` context
  and `WeeklyPlanRemainingPresenter` are removed. Home uses the new
  `.observations` surface; the generated copy is rejected if it invents
  “sessions remain / sessions left / training days left”.
- **Rep-scheme menu is isolated from live-workout redraws.**
  `SessionRepSchemeSection` is `Equatable` on its ladder and rendered with
  `.equatable()`; the menu also opts out of inherited animation. Unrelated
  timer/HR updates therefore no longer rebuild the menu's presentation
  transaction.
- **Plan-editor rows no longer rescan history from `body`.** The editor keeps
  one `lastTimeTexts` snapshot, rebuilt only when rows/history change. Applying
  a new rep structure no longer triggers N history indexes (the audit's top
  rep-scheme hitch).
- **The Watch Exercises page is visibility-gated.** The strength pager keeps
  the page alive, but while the Set Card is showing it no longer recomputes
  every exercise's completed/planned sets on each logged set.
- **Watch Home pages are lazy.** The page-style `TabView` still owns four peer
  pages, but This Week, Muscle Groups, and My Workouts render `Color.clear`
  until visible. Their expensive ring geometry, anatomy maps, 20-row volume
  list, and SwiftData history are not built behind Today.
- **Watch muscle dictionaries are decoded once per page build.** Previously
  `sets` and `targets` were computed properties read repeatedly inside the
  20-row loop and for every anatomy layer.
- **Existing off-main paths were verified and kept:** `HomeCoachModel`'s
  container path fetches and computes in `Task.detached`; exercise-picker
  indexes load from a background `ModelContext`; Watch My Workouts fetches its
  bounded history off-main; the live set editor no longer scans history when
  opened.

## Annotation categories that remain legitimately main-actor-bound

| Category | Why it stays on the main actor |
| --- | --- |
| SwiftUI `View` state, `@Observable` presentation models, coordinators | UI state must be mutated on the main actor. The audit found no synchronous heavy loops in view `body` after the changes above. |
| SwiftData `ModelContext` extraction and relationship faults | SwiftData models and relationships are not safe to fault from concurrent executors. Long computations are detached after extraction; the code comments at `HomeCoachModel.snapshotAsync` document the boundary. |
| HealthKit, WatchConnectivity, AVFoundation, WidgetKit callbacks | Framework callbacks and sessions are main-actor/queue-bound; handlers only translate into small state changes or hand work to existing background queues. |
| Presentation sequencing (`Task { @MainActor in ... }` after a sheet/dialog) | Deliberate short hops that let SwiftUI finish a presentation transaction; no file or database work runs inside them. |
| Cue/audio/haptic controllers | `AVAudioSession`, timers, and `WKInterfaceDevice` haptics require main-actor coordination. |

## Remaining larger opportunities

The audit also identified work that is real but too invasive for this batch:
`SuggestedExerciseRequestFactory.make` still builds its input synchronously on
tap; `WatchWorkoutManager.init` loads several durable stores before first paint;
the HR outbox rewrites its journal on the main actor per sample; the Watch
mesocycle mirror is encoded/decoded on main during sync; draft-editor rep
steppers encode/save the full plan; and PR-timeline share PNGs render from row
bodies. Each has a concrete follow-up (background `ModelContext` + `detached`
input assembly, async bootstrap, coalesced outbox writes, revision sidecar,
debounced draft saves, and tap-time share rendering) and should be scheduled as
its own performance batch.

## Manual follow-up

Rendered behavior still needs a device check because this repository has no UI
test target: open the Rep scheme menu repeatedly while the workout timer runs,
then swipe the Watch Today/This Week/Muscle Groups pages and confirm the first
frame is responsive.
