# Main-actor audit (2026-12-08; Watch follow-up 2026-12-15)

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
- **Rep-scheme menu no longer inherits live-workout animation.**
  `SessionRepSchemeSection` opts out of the parent transaction so the live
  timer/HR redraws cannot animate its presentation. The dominant repeated-work
  path was the plan editor, below.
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

## 2026-12-15 follow-up: Home observations cache + Watch faces

- **Home Observations now does no fetch/pipeline/cache work on the main actor.**
  `HomeObservationsBar` delegates to `HomeObservationSnapshotService` and
  `HomeObservationCacheStore` (an actor with bounded memory + disk entries).
  Metadata fingerprinting, SwiftData fetches, Coach snapshot construction, and
  observation projection run in detached utility tasks. The bar restores the
  latest same-day payload without clearing visible suggestions, coalesces
  in-flight builds, and only assigns state when the suggestion list changes;
  it never touches the Home dashboard, Today suggestion, or recommendation
  state.
- **Watch Lift/Cardio suggestions decode the 12-week mirror off-main.**
  `WatchHomeSuggestedStrengthView` and `WatchCardioSuggestReviewView` load
  `WatchMesocycleMirrorStore` inside `Task.detached` before building their
  suggestion; the Lift preview records the envelope's own revision so the
  asynchronous revision load cannot trigger a duplicate rebuild.
- **Watch mirror sync and cold-launch revision read moved off-main.**
  `WatchWorkoutManager` no longer decodes the mirror in `init` or on incoming
  application-context checks. Mirror file application, revision reads, and
  mismatch detection run in detached tasks and only publish the revision back
  on the main actor.
- **Watch Yoga list expands plans off-main once.** `WatchYogaHomeView` caches
  `[YogaRoutinePlan]` state built in a detached task from the actor-isolated
  catalog, keyed by locale, instead of rebuilding plans inside `List` body.
- **Watch strength startup reads history off-main.** `WatchStrengthView`'s
  startup awaits a detached background `ModelContext` fetch for the bounded
  20-session rep-scheme lookup before constructing the flow model on the main
  context.
- **Watch workout summary presentation build moved off-main.**
  `WatchStrengthSummaryView` now builds the HR walk/presentation in a detached
  task keyed by the recorded HR sample count instead of on the main actor.
- **Watch Home recent-cardio scan is bounded.** `recentCardioTypes` stops as
  soon as it fills the three visible slots instead of filtering/mapping the
  entire cardio history on every Home body evaluation.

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
