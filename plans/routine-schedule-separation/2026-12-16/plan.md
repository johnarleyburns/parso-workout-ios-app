# Routine / schedule separation plan

Date: 2026-12-16
Status: implementation starting (Phase 1 in the accompanying TDD PR)

## Problem

Cladiron already lets a user build a reusable routine and put a workout on the
Calendar, but the persisted schedule row currently carries both:

- the **temporal rule** (date, repeating weekdays, duration, calendar day), and
- the **workout content snapshot** (strength plan, yoga poses, cardio type), and
- the **status of every occurrence** through one row-level `statusRaw`.

That coupling creates four user-facing bugs:

1. Completing a repeating schedule sets the whole row to `completed`, so future
   occurrences disappear instead of only that day's session being done.
2. Skipping or moving one day is impossible without rewriting the whole series,
   and there is no explicit end date or per-occurrence exception.
3. Saving an edited routine silently rewrites all future schedules through
   `updateSchedules`, including rows the user may have deliberately changed for
   one day; there is no explicit propagation decision.
4. Expansion ignores the stored timezone/day key in several places and Watch's
   Today plan does not receive user-scheduled occurrences, so "today's workout"
   can disagree between phone and wrist.

## What the code does today

- `CadenceCore/Sources/CadenceCore/ScheduledWorkout.swift` stores
  `scheduledDate`, `scheduledDayKey`, `timeZoneIdentifier`, `title`,
  `payloadData`, `payloadVersion`, `statusRaw`, `startedSessionID`,
  `durationMinutes`, `repeatWeekdaysRaw`, `deletedAt`, `originDevice`.
- `CadencePhoneFeatures/ScheduledWorkoutStore.swift` defines
  `ScheduledWorkoutPayload` (strength/cardio/yoga snapshots), `create/update`,
  row-level `markStarted/markCompleted/markAbandoned/cancel`, and
  `updateSchedules` routine-to-schedule propagation.
- `CadencePhoneFeatures/ScheduleCalendar.swift` has
  `ScheduledWorkoutSnapshot`, `ScheduledWorkoutOccurrence`, and
  `ScheduledWorkoutOccurrencePresenter` expansion using the caller's
  `Calendar.current`; completion/cancel hides an entire row.
- `HomeTodaySchedule.swift` expands today's items for the Home "Your Schedule
  Today" card. `CalendarView` queries `ScheduledWorkout` directly and edits a
  whole row via `CalendarEditScheduleView` / `ScheduleWorkoutSection`.
- `RoutineDetailView`, `CustomRoutineEditorView+Schedule`,
  `YogaRoutineDetailView`, cardio setup, and `IntervalSetupView` all encode a
  payload and call `ScheduleWorkoutSection`, which calls
  `ScheduledWorkoutStore.create/update`.
- `CustomRoutineEditorView+Schedule.syncExistingSchedule` and the yoga builder
  call `ScheduledWorkoutStore.updateSchedules` when a routine is saved.
- `WatchSync.TodayPlan` has additive `Session` fields and is generated from the
  coach plan; it does not yet merge user schedules.
- `NativeDatabaseExport` archives every persisted row through explicit Codable
  DTOs, so any new persisted field must be added there too.

## Research signal / best practices

- **Calendar systems separate series rules from occurrences.** RFC 5545 models
  a recurring event as `DTSTART + RRULE + RDATE/EXDATE`; single edits become
  exceptions; cancelled occurrences are retained tombstones. Google Calendar
  gives each exception a parent event ID plus original start time. Nylas uses a
  master event ID and retains cancelled instances. Always expand with an
  explicit timezone.
- **Martin Fowler: model `Schedule` separately from `Event`.** The temporal
  expression belongs to a schedule object queried for occurrences rather than
  embedded in each event definition.
- **Product scheduling precedents (Trainerize and fitness planning tools):**
  pick a routine/workout first, then a repeat rule (e.g. Mon/Wed/Fri for three
  weeks); show the result on a calendar and Today; support rescheduling and
  rest days without destroying the routine.
- **Domain rules:**
  - Routine = reusable definition (what to do). Schedule = temporal intent
    (when). A schedule points at a routine reference and freezes an execution
    snapshot so it can start offline and preserve history if the routine later
    changes or is deleted.
  - Occurrence state belongs to `(scheduleID, localDayKey)`, never to the
    repeating series row.
  - Local calendar semantics need an explicit `dayKey` (`yyyy-MM-dd`) plus
    timezone; never rely on the current device calendar for stored rules.
  - Editing a routine never silently rewrites individually edited future
    occurrences or completed history. Propagation is explicit opt-in.
  - Lifecycle changes are soft: skip/cancel/reschedule/restore keep the original
    schedule and occurrence state readable.
  - Today/Home answers "what am I doing today + Start"; Routine detail answers
    "what is inside + Schedule this routine"; Calendar shows the series and
    exceptions; progressive disclosure keeps the default simple (one-off or
    weekday repeat with optional end date).
  - Watch today projection merges user-scheduled occurrences additively while
    keeping coach suggestions distinguishable.

## Design

### 1. Routine reference is separate from schedule content

Introduce a small Codable value in `CadenceCore`:

```swift
public enum RoutineReferenceKind: String, Codable, Sendable {
    case strengthBuiltIn, strengthCustom, yogaBuiltIn, yogaCustom,
         cardio, personalized, interval
}

public struct RoutineReference: Codable, Hashable, Sendable {
    public var kind: RoutineReferenceKind
    public var identifier: String
}
```

- New additive columns on `ScheduledWorkout`: `routineKindRaw` and
  `routineIdentifier`. Legacy rows keep empty values and derive an equivalent
  reference from their existing payload at read time through
  `RoutineReferenceResolver`; no row is rewritten during migration.
- The schedule continues to store `payloadData` as the frozen execution
  snapshot. Starting a scheduled item never needs the mutable routine row to
  still exist.
- Built-in/custom routine and cardio/yoga call sites resolve a stable reference
  from the payload (custom routine UUID, custom yoga ID prefix, yoga plan ID,
  cardio type raw, interval protocol ID when available; built-in strength
  reference derives from the payload title until the schedule section receives
  the catalog ID).

### 2. Occurrence state is separate from the repeating rule

Add an additive `occurrenceStatesData` JSON column on `ScheduledWorkout`
holding sorted `ScheduleOccurrenceOverride` values keyed by the original local
`occurrenceDayKey`. (Phase 1 keeps this as one Codable column on the schedule
row for lightweight SwiftData migration and complete native-export coverage;
the value type is already keyed by `(scheduleID, occurrenceDayKey)` and can be
promoted to its own model later without changing callers.)

```swift
public enum ScheduleOccurrenceStatus: String, Codable, Sendable {
    case scheduled, started, completed, skipped, rescheduled, cancelled
}

public struct ScheduleOccurrenceOverride: Codable, Equatable, Sendable {
    public var occurrenceDayKey: String      // original local yyyy-MM-dd
    public var status: ScheduleOccurrenceStatus
    public var sessionID: UUID?
    public var rescheduledDate: Date?
    public var rescheduledDayKey: String?
    public var updatedAt: Date
}
```

Also add `repeatEndDayKey` (inclusive local day key; empty = no end) to the
rule/draft. Existing one-off and repeating semantics stay unchanged when the
new fields are empty.

### 3. Expansion engine honors timezone, day keys, end date, and exceptions

`ScheduledWorkoutOccurrencePresenter` extends the existing snapshot/occurrence
types with defaulted fields so all call sites stay source-compatible:

- Snapshot carries `routineReference`, `timeZoneIdentifier`, `scheduledDayKey`,
  `repeatEndDayKey`, and `occurrenceOverrides`.
- Occurrences carry `occurrenceDayKey`, `status`, `routineReference`, and
  `sessionID` (defaulted).
- Expansion runs in the schedule's stored timezone when present, falls back to
  the caller calendar, anchors on `scheduledDayKey`, stops at `repeatEndDayKey`,
  and applies overrides:
  - `.skipped/.cancelled` -> omitted from visible occurrences, state retained.
  - `.completed` -> omitted for that day only; later repeat occurrences remain.
  - `.rescheduled` -> emitted on the rescheduled date with the original
    occurrence identity/day key.
  - `.started/.scheduled` -> emitted with that status so UI can reflect it.
- A repeating row whose legacy `statusRaw` is `completed` no longer hides all
  future occurrences; one-off completed/cancelled/deleted rows stay hidden.
- Row-level store APIs keep their old behavior for one-off rows. For repeating
  rows, `markStarted` / `markCompleted` / `markAbandoned` write occurrence
  state for the occurrence day passed by the caller (default now) instead of
  mutating the whole rule.

### 4. Explicit schedule operations (store)

Add occurrence store APIs, all additive and soft:

- `markOccurrenceStarted(recordID:occurrenceDayKey:sessionID:in:now:)`
- `markOccurrenceCompleted(recordID:occurrenceDayKey:in:now:)`
- `skipOccurrence(recordID:occurrenceDayKey:in:now:)`
- `rescheduleOccurrence(recordID:occurrenceDayKey:to:in:calendar:now:)`
- `restoreOccurrence(recordID:occurrenceDayKey:in:now:)`

They only update `occurrenceStatesData` + `updatedAt`, never delete rows or
overwrite the frozen payload. Existing `markStarted/markCompleted` gain an
optional occurrence date parameter and route repeating rows to occurrence
state while preserving one-off row behavior and legacy data.

`ScheduledWorkoutStore.create/update` persist `routineReference` and
`repeatEndDayKey`; update preserves existing occurrence overrides and never
wipes individual edits. `updateSchedules` (routine rename/content sync) keeps
updating the snapshot/reference while leaving per-occurrence overrides intact.
`NativeDatabaseExport` adds optional archive fields for all new columns so JSON
export/import round-trips them and older archives still decode.

## User flows (natural, no extra ceremony)

- **Today / Home:** existing "Your Schedule Today" card reads occurrences from
  the engine; Start marks only today's occurrence started, and finishing marks
  only that day completed. Repeating schedules stay on future days.
- **Calendar:** month cells read the same expanded occurrences; tapping an
  occurrence still opens the schedule editor; Skip/Reschedule/Restore APIs are
  ready for the next UI surface without changing persistence again.
- **Routine detail / saved routine:** schedule section remains "Schedule this
  workout", storing the routine reference and snapshot separately; editing the
  routine updates the reference/content snapshot but never deletes history or
  individual occurrence overrides.
- **Watch:** the same occurrence projection can be merged into
  `WatchSync.TodayPlan` additively (see rollout table; phone flows first).

## Schema / data model deltas (all additive, non-destructive)

| Persisted model | Additive field | Default | Legacy handling |
| --- | --- | --- | --- |
| `ScheduledWorkout` | `routineKindRaw: String` | `""` | empty -> derive from payload in read path |
| `ScheduledWorkout` | `routineIdentifier: String` | `""` | empty -> derive from payload in read path |
| `ScheduledWorkout` | `repeatEndDayKey: String` | `""` | empty = unbounded repeat (old behavior) |
| `ScheduledWorkout` | `occurrenceStatesData: Data` | `Data()` | empty = no overrides (old behavior) |

No existing column is removed, renamed, nulled, or rewritten. `ScheduledWorkout`
rows, custom routines, sessions, and history are preserved. `NativeDatabaseExport`
adds optional optional fields to preserve old archive decoding and writes them
on new exports.

## Rollout table

| Phase | Branch / PR | Scope | Depends on |
| --- | --- | --- | --- |
| 1 | `feat/routine-schedule-separation` | Core reference + occurrence override values, additive columns, timezone/end-day/exception expansion, store occurrence APIs, start/complete routing for repeating rows, export round-trip, regression tests, this plan | — |
| 2 | follow-up | Today card / Calendar UI for skip, restore, "Ends on" date, and per-occurrence reschedule; localize new strings | 1 |
| 3 | follow-up | Watch `TodayPlan` user-scheduled occurrences + Watch start/completion provenance | 1 |
| 4 | follow-up | Explicit "Update scheduled instances?" prompt on routine edit, optional standalone occurrence model if scale requires it | 1–2 |

## Testing strategy

Swift Testing lowest-layer tests (headless `swift test`), written failing first:

- **Pure expansion tests:** repeating schedule still expands as before; explicit
  timezone day key across a UTC/offset change; `repeatEndDayKey` is inclusive;
  skipped occurrence hides only that day; completed occurrence hides only that
  day and future repeats remain; rescheduled occurrence moves to new date while
  preserving occurrence day key; restore brings it back; one-off completed/
  deleted behavior unchanged.
- **Reference tests:** resolver maps strength custom, built-in strength/yoga,
  custom yoga, cardio, personalized to stable references; legacy payload still
  resolves; snapshot derives reference from legacy empty columns.
- **SwiftData store preservation tests (Apple platforms):** create/update write
  new fields without touching legacy rows; completing a repeating occurrence
  leaves row and other occurrences intact; editing the rule keeps per-occurrence
  overrides; skip/restore never delete rows; soft-cancel keeps history.
- **Native export round-trip test:** new fields survive export/import; an older
  archive without optional fields still decodes to legacy defaults.
- **Source guardrail tests:** schedule view files stay within LOC budget and use
  store occurrence APIs rather than mutating row status for repeating rows.

## Open questions / decision sheet

1. Should built-in strength schedules eventually carry the catalog `WorkoutPlan`
   id instead of deriving from snapshot title? Phase 1 adds the resolver seam;
   a follow-up can pass explicit IDs from routine detail call sites without a
   schema change.
2. Should the occurrence state column be promoted to a standalone SwiftData
   model if schedules grow many exceptions? The value type/keying already match
   that migration; not needed for current density.
3. Should routine edit always prompt "update future schedules?" or only when a
   scheduled copy exists? Phase 4 proposes explicit prompt; Phase 1 preserves
   existing sync call sites and protects occurrence overrides.
4. Watch parity requires a WatchConnectivity Today plan schema bump; additive
   Session fields allow older watches to ignore user-scheduled rows until the
   Watch UI phase ships.
