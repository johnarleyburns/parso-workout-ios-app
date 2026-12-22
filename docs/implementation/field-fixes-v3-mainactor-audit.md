# Field fixes v3 — MainActor / render-path audit

Date: 2026-12-19. Scope: Today (Home), active strength session, active cardio /
interval / swim sessions, workout summary, Progress weekly header, Coach says,
root tab shell, and Watch-sync observers.

## Honest measurement boundary

This Linux agent has no physical iPhone, Xcode Instruments, Time Profiler, or
Animation Hitches trace tooling. Everything below is a **source-level audit**
with deterministic unit/structural guard tests (`FieldIssuesV3RegressionTests`,
`ActiveWorkoutModelTests`, `TodaySuggestionLaunchBuilderTests`, existing
`HomeRenderPathGuardTests` / `HomeObservationIsolationGuardTests` /
`HomePerformanceContractTests`). No p95 frame time, hitch count, or device
trace is claimed. Physical-device profiling remains an owner/QA follow-up on the
TestFlight build.

## Audit method

For each surface we enumerated (1) observable reads in a view body, (2) timer or
NotificationCenter publishers that mutate observable state, (3) any
history/persistence traversal reachable from a body or a per-event handler, and
(4) in-flight async work without cancellation/generation guards. The failure
mode being removed is a **periodic invalidation multiplier**: one 1 s/5 s tick
or one set-save event that mutates shared `@Observable` state, causing SwiftUI to
re-evaluate a large ancestor body (and its injected children) even when the
visible change belongs to a tiny leaf.

## Findings fixed

| Hot path | Before (source-level) | After | Guard |
|---|---|---|---|
| Rest timer | `RestTimerBar` called `onChange(model.endsAt)` every tick; `syncRestAlarm` assigned `active.restEndsAt` every second, invalidating the root/session/ActiveWorkout observers while resting | `onChange` fires only when `endsAt` actually changes (start, +30s, skip, complete) | `restTimerPublishesOnlyRealEndTimeChanges` |
| Active strength heartbeat | 5 s timer publisher lived on `SessionView` itself | Leaf `SessionIdleTicker` owns the timer; parent body is not ticked | `restTimerPublishesOnlyRealEndTimeChanges` |
| Strength set save while Home is covered | `.workoutVolumeChanged` synchronously called `makeDashboard()` + `savePlatformSnapshot()` (Watch snapshot/context write) on every set, even though Home was behind the full-screen cover | Handler only accumulates `liveVolumeDelta`; while a live workout is active it defers dashboard/history republish to the single finish-path `historyRefreshToken` bump | `homeVolumeChangeDoesNotRebuildDashboardOrWatchSnapshotPerSet` |
| Today completion strip | `homeCompletedDayOffsets` walked `sessions`, `cardio`, and `mindfulnessSessions` on every `HomeView` body evaluation | Computed once in the background activity projection and stored as a `Set<Int>` value (`HomeWeekCompletedOffsets`) | `completedDayOffsetsAreProjectedOffTheRenderPath` |
| Today Coach history projection | `refreshTodayCoachProjectionCache` called `homeCoachTodayProjection()` on the main actor, walking all sessions/cardio/mindfulness through `HomeWeeklyCoachHistory.make` on every projection-key change | The history aggregation and eligible-history check run in `Task.detached` on a background `ModelContext`; only value types return to the main actor to build the presentation and refresh context | `todayCoachProjectionRunsHistoryAggregationOffMain` |
| Live volume refresh | Every `refreshLiveVolume()` detached an uncancelled task that could overwrite state with a stale result | Monotonic `liveVolumeGeneration` + stored cancellable task; detached worker checks cancellation and the main-actor apply checks generation equality | `liveVolumeRefreshIsGenerationGuardAndCancelled` |
| Root 5 s heartbeat | Every pulse spawned `reconcilePhoneCardio()` even with no cardio session, wrote strength heartbeat even with no workout, and synced/reconciled Live Activity while idle | Each branch is gated on a live strength/cardio session; idle pulse performs no coordinator or Live Activity work | `rootHeartbeatAndSaveObserverDoNoIdleOrSetLoopWork` |
| `ModelContext.didSave` | Every set save scheduled the debounced Watch cardio-history scan | Observer skips while a strength workout is active; `.workoutHistoryChanged` at completion still publishes final history | `rootHeartbeatAndSaveObserverDoNoIdleOrSetLoopWork` |
| Coach says live surfaces | Model-unavailable devices showed “Coach currently unavailable” and live cardio refreshed on a 30 s bucket (2 model attempts/min); active strength had no shared Coach says card | Grounded deterministic sentence from `CoachSaysContext.facts` renders on first frame; optional model text can only replace it when grounded. Live cardio/interval/swim buckets are 60 s; active strength shows the shared card with a refresh key bounded by set/exercise count and elapsed minutes | `coachSaysFallsBackToGroundedFactsAndNeverClaimsUnavailableWithFacts`, `liveStrengthAndCardioCoachSaysUseBoundedRefreshKeys` |
| Empty routine / sheet dismissal | Starting from a sheet presented the root workout cover in the same transaction as sheet dismissal; Resume reassigning the same `presentedSurface` identity was a no-op | Quick Lift stores a `QuickLiftStartRequest` and launches from the outer sheet's `onDismiss`; inner sheet dismisses via `deliverPendingStart`; `ActiveWorkoutModel.present()` clears and re-emits the same session identity on the next main-actor turn when needed | `quickLiftDefersWorkoutStartUntilBothSheetsDismiss`, `ActiveWorkoutModelTests` |

## Invalidation-rate arithmetic

For a fixed 60 s window and a typical rest/set loop:

- Root/ActiveWorkout rest-end mutations: before 60/min per resting minute
  (1 Hz timer) → after ≤ 2/min (start/end transitions).
- Idle foreground root heartbeat side effects: before 12/min
  (`reconcilePhoneCardio` Task + Live Activity reconcile) → after 0/min.
- Home dashboard/Watch snapshot rebuilds per logged set: before 1 per set,
  each doing a full `makeDashboard()` plus snapshot save → after 0 per set while
  the workout cover is up, with one republish on completion/history change.
- Home per-body history scans: before `O(S + C + M)` per body evaluation where
  `S`, `C`, `M` are total session/cardio/mindfulness counts → after `O(1)` body
  read of a cached `Set<Int>` computed once per activity projection revision.
- Live cardio Coach says refresh attempts: before 2/min → after 1/min per active
  cardio surface (strength refresh keyed on set/exercise and elapsed-minute
  buckets, not seconds).

## Remaining known sources (not claimed fixed)

- Cardio live screens still re-render their metric subtree each second because
  `CardioRecorder` is `@Observable` and elapsed/distance/HR are intentionally
  live. Fully isolating each metric leaf is a candidate for a dedicated follow-up
  with device traces.
- `HomeView+Dashboard.swift` uses `AnyView` at the dashboard wrapper boundaries;
  removing those requires retructuring the large result builder and should be
  validated with compile-time and simulator captures.
- WatchConnectivity payload builds and HealthKit imports already run off the
  main actor in detached tasks; they remain bounded by tracker fingerprints.
- Physical-device p95/hitch measurements are BLOCKED on this agent and must be
  collected on hardware before claiming a frame-time win.

## Follow-up: Today feedback loop & active-cardio parent invalidations (2026-12-20)

Physical-device profiling remains BLOCKED on this Linux agent; no frame-time or
hitch number is claimed. This pass removes deterministic source-level loops:

- **Today weather self-restart loop**: `HomeRecommendationRefreshKey` embedded
  the fetched `weather` and `weatherCachedAt` values while
  `refreshHomeRecommendation()` wrote a fresh `Date()` back into
  `homeCoachWeatherCachedAt` on every run. Because SwiftUI cancels and restarts
  a `.task(id:)` whenever its identity changes, one weather read immediately
  cancelled its own task and started another, toggling
  `homeCoachWeatherFetchState` between `.checking` and `.available` (and
  re-running the Coach projection) indefinitely. The task identity now contains
  only bounded weather trigger data (20-minute wall-clock slot + explicit retry
  token); a still-valid snapshot is reused without writing state, and weather
  state writes are guarded by equality.
- **Projection churn**: the Coach projection key no longer embeds the whole
  dashboard/weekly snapshot, and the expensive weekly-history aggregation is
  cached by a content key (history token + counts + day/time bucket + schedule +
  weather eligibility + recommendation). Transient weather/projection state
  changes reuse the cached history instead of fetching all sessions/cardio/
  mindfulness again.
- **History refresh flash**: `refreshHomeActivitySnapshot()` no longer flips
  `dashboardActivityReady` back to `false` at the start of every refresh; the
  last settled projection stays visible while a cache miss computes off-main.
  Value-equality guards prevent no-op state writes, and the activity task
  performs one coherent dashboard/Watch publish after both projections land.
- **Active cardio parents**: `RecordCardioView`, `OutdoorCardioView`, and
  `SwimRecordView` no longer write a 1 Hz `now` state or observe recorder
  elapsed/distance/HR properties in their parent bodies. The timer is a leaf
  `PhoneCardioTickTicker`, and elapsed/distance/pace/HR/map/Coach says live in
  small leaf views/TimelineViews so only those subtrees redraw each second.
- **Root/other surfaces**: Watch-sync toast observation moved into a leaf host
  so Watch handshake updates do not re-evaluate `RootTabView` and every mounted
  tab; Calendar computes the month occurrence map/grid/dates once per body
  instead of re-expanding every schedule inside each of 42 day cells; the
  weekly workout list groups entries once; Home completion-strip weekday labels
  reuse a static formatter; and `WorkoutSummaryView` builds its sections lazily.

Regression guards live in `MainActorPlagueRegressionTests`.

## Second pass: residual periodic writes and active interval redraws (2026-12-20)

Physical-device profiling remains BLOCKED on this Linux agent; no frame-time or
hitch number is claimed. This pass traced the remaining periodic producers:

- **Watch HR write amplification**: every durable Watch HR batch called
  `PhoneStrengthHeartRateRecorder.flush()` and the recorder also flushed every
  six accepted samples. During a Watch-HR strength workout that committed
  SwiftData on the main actor every 6–10 s, invalidating Home/Progress/Calendar
  `@Query` arrays and redrawing the live session while scrolling. The recorder
  now coalesces automatic writes to a 60 s wall-clock floor (hard-capped at 120
  buffered samples), treats a clean flush as a no-op, and `AppModel` reports
  not-yet-durable to the Watch outbox until the commit actually lands so the
  Watch retains and retries the batch instead of acknowledging dropped data.
  Leaving the foreground flushes the active recorder once; finalization and
  duplicate finalization replays no longer commit unchanged summaries.
- **Launch HealthKit task identity**: the Today health-read `.task` lived inside
  `HomeView`'s `AnyView` navigation wrapper. It now runs once from the stable
  outer lifecycle wrapper with an explicit one-shot flag, and all loaded values
  are equality-guarded before publishing, so a body evaluation can never
  re-enter the launch reads/settling sleep.
- **Root idle heartbeat**: the 5 s pulse no longer calls
  `WorkoutLiveActivityCoordinator.reconcile` while idle (it touched ActivityKit's
  synchronous `Activity.activities` IPC every 5 s). Launch, scene transitions
  and workout-boundary hooks still perform orphan reconciliation.
- **Active interval screen**: the 0.5 s runner clock drove the whole interval
  `ScrollView` (Coach says, map, HR, progress) through a parent body that read
  `runner.now`. The parent now reads only static/rare state; phase background,
  phase/countdown, round, progress, HR, route, add-minute, phase-change observer
  and countdown overlay are leaf views, and the last-3 s flash is rendered from
  the background leaf's timeline instead of parent `flashOn` state. HR samples
  live in a non-view `IntervalHRTracker` so appending them does not invalidate
  the parent.
- **Progress render-path projections**: the weekly rings projection and 17-week
  consistency summary moved out of `ProgressView` body evaluations into the
  existing detached preparation task; `progressWeeklyDisplay` now reads the
  prepared values.
- **Leaf timelines**: `WallClockLabel` updates once per minute (matching its
  copy), live Coach says hosts on steady cardio refresh on a minute bucket, and
  the guided warm-up/cool-down clock no longer redraws at 4 Hz.

Regression guards live in `SecondPassMainActorPlagueTests` and
`PhoneStrengthHeartRateRecorderTests`.

## Third pass: explicit history mirrors and leaf-owned live observations (2026-12-20)

Physical-device profiling remains BLOCKED on this Linux agent; no frame-time or
hitch number is claimed. This pass removes the remaining reactive query and
periodic-observation paths around Today, Progress, the active strength session
and the pre-workout HR gate:

- **Today all-history queries**: `HomeView` no longer owns `@Query` arrays for
  sessions, cardio, mindfulness, assessments, readiness, schedules or favorites.
  A single explicit `HomeHistoryMirror` reloads those snapshots only after real
  history/schedule/assessment/readiness changes (plus the one-shot launch load),
  so a live strength HR flush no longer re-evaluates the whole Today tree.
  Schedule-only edits reload just the small schedule set.
- **Progress all-history queries**: `ProgressAnalyticsView` uses the same
  explicit history mirror instead of five all-history `@Query` arrays, and its
  session signature is derived on reload rather than mapped in every body.
  Completion/save paths now broadcast `.workoutHistoryChanged` so every mounted
  mirror refreshes together.
- **Active strength session**: `SessionView` loads its small partner roster into
  plain state on appear/partner add instead of observing `Person` with `@Query`,
  removing another query invalidation from the live workout cover.
- **Pre-workout HR gate**: the root `PreWorkoutHRView` is observation-free; the
  strap row, Watch card, intensity estimate and Continue/Cancel actions are leaf
  views, and only the Watch card owns the 1 s freshness tick. Strap/Watch HR
  samples no longer redraw the whole gate.
- **One-shot Today summary prompt**: the post-workout "View summary" Coach state
  clears when the summary opens, another workout starts, or the local day rolls
  over instead of sticking for the rest of the day.
- **Idle heartbeat writes**: the 5 s root heartbeat's Live Activity request poll
  returns without removing/writing the app-group defaults key when no request is
  present.

Regression guards live in `SecondPassMainActorPlagueTests`,
`PlatformSnapshotTests` and the existing MainActor audit suites.

## Fourth pass: redesign scroll-path audit and Watch chrome redesign (2026-12-21)

Physical-device profiling remains BLOCKED on this Linux agent; no Instruments,
frame-time, hitch, or simulator run is claimed for this pass. These are
source-level fixes with structural guards only.

### Phone / shared presentation path

- **Synchronous image work**: Yoga photo views, custom pose/exercise editors,
  and exercise previews no longer call `UIImage(data:)`,
  `UIImage(contentsOfFile:)`, or file reads inside button rows or picker bodies.
  `DecodedImageBitmap` + `ImageBitmapDecoder` perform ImageIO downsample/orient
  work off-main and return Sendable bytes; `YogaImagePipeline` caches bounded
  images and coalesces in-flight requests. `YogaPhotoView` publishes a
  `CGImage` from a `.task(id:)` keyed by media signature/size.
- **Per-body plan/search expansion**: `YogaLibraryPresentation` snapshots custom
  routine values on the main actor and builds merged plans, pose search index,
  localization, and custom-routine decoding in `Task.detached`. Yoga home,
  start, calendar picker, routine builder, Find yoga pickers, and pose picker
  read prepared values instead of rebuilding catalogs per body or scrolling row.
- **PR timeline**: row presentation, exercise lookup, and share-card work moved
  behind `PRTimelinePrepared` computed off-main. Share actions use a lazy
  `PRSharePayload: Transferable` so `ShareCardRenderer` only rasterizes PNG
  bytes when the user actually invokes Share.
- **Progress / history reads**: exercise progress and exercise detail trend
  series are loaded with background `ModelContext` reads and published once per
  input key. HealthKit sample callbacks aggregate/downsample into Sendable
  values before returning; `HRConnectView` no longer owns a 1 Hz parent state
  loop and uses leaf `TimelineView`s.
- **Date formatting in list rows**: per-row `DateFormatter()` allocations were
  replaced with value `Date.FormatStyle` formatting in PR, consistency,
  schedule, and progress presenters.
- Guards: `RedesignMainActorAuditTests` and
  `YogaLibraryPresentationTests` pin the off-main dataflow and pure
  presentation behavior.

### Watch redesign path

- **Top toolbar buttons moved to bottom actions**: `WatchStatusRowScreen`
  renders only the status-row title; its `leading`/`trailing` actions
  (including automatic back) are rendered as full-width pill buttons in a
  bottom safe-area action bar. Back chevrons are replaced with a large
  `"Dismiss"` action (`WatchBackButton`). Custom trailing actions (Details,
  Filters, Suggest another, Reorder, Done, etc.) follow the same bottom bar.
  The inline preview back chevron in `WatchAddExercisePreview` moved to a
  bottom Dismiss inside its scroll content, and `WatchSuggestedExerciseView`'s
  Back chevron was replaced by bottom Dismiss.
- **Scrollable faces**: strength summary/paused controls, rest, set entry,
  numeric entry keypad, set-save failure, cardio controls/starting/live,
  cardio setup chooser/steady/review, interval warm-up/cool-down and work/rest
  faces, and phase timers now sit in vertical `ScrollView`s. A source guard
  scans Watch faces with screen titles to require a scroll container.
- **Floatable warm-up/cool-down toolbars**: `WatchPhaseTimerView` and
  `WatchIntervalPhaseTimerFace` use a bottom floating translucent capsule
  toolbar above the scroll content instead of pushing controls below the
  viewport.
- **Active strength pager order**: pages are fixed as Summary (`Page.summary`),
  Exercise List (`Page.exercises`), Set Entry (`Page.setEntry`), Find Exercise
  (`Page.findExercise`), Heart Rate (`Page.heart`). Entering add/coach mode
  selects the dedicated Find Exercise page (never replaces Set Entry); leaving
  it returns to the Exercise List. The summary page title now says `"Summary"`.
  The Find Exercise page is lazily built only when selected to avoid eager
  catalog work in the pager.
- **Coach's Pick title and routine name**: `WatchHomeSuggestedStrengthView`
  uses `"Coach's Pick"` in the shared title chrome and the nested
  `"Suggested"` title was removed. Generated/`previewLaunch` proposals set the
  routine title to localized `"Custom Routine"` (builder + watch view +
  screenshot fixture), with the key added to Watch and CadenceFeatures string
  catalogs. `WatchHomeSuggestedStrengthView` no longer shows the internal
  `"Lift"` title.
- Guards: `WatchRedesign20261221GuardTests` locks the chrome/action layout,
  scrollability, floating toolbars, pager tags/order, Coach's Pick copy, and
  `"Custom Routine"` catalogs. Existing structural guards that asserted the old
  non-scrolling set-entry/rest/cardio faces, `"Controls"` summary title, and
  old Coach's Pick `"Strength"` title were updated to the new requirements.
