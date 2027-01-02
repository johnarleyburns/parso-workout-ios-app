# CLAUDE.md — Cadence

Project memory for Claude Code. This file is the quick, durable context. The code is the rule: the `docs/` directory exists only for historical reasons and must not be relied upon; when docs and code disagree, the code wins. Keep it short — prune anything Claude learns on its own.

## Swift 6 hard rule

This repository is fully on Swift 6 language mode with complete strict-concurrency checking and is kept as warning-free as the selected toolchain permits. Do not introduce or permit any deviation, mixed Swift modes, warning suppression, or unexplained concurrency escape hatch. A commit runs the SwiftPM package tests only. A push runs no tests.

## Definition of done: a successful TestFlight build

A task is **not** complete when the PR merges, when PR checks turn green, when
the host suite passes, or when the archive step succeeds. It is complete only
when the post-merge **iOS** run (`ios.yml` on `main`) has produced a TestFlight
build that App Store Connect accepts and the build is available to testers.

- A green PR, a green archive, an upload command that ran, or a merged PR is
  necessary but not sufficient.
- If the post-merge release run fails, hangs, is cancelled, or skips the upload
  job, the task is still open. Open a repair PR (never rewrite `main`), fix the
  release blocker, and repeat until the exact version/build exists.
- Report the exact **version (build)** and whether App Store Connect reports it
  `VALID`/available. Do not say "succeeded" or "done" without that build.
- A passing host suite on one runner does not prove the release runner will
  finish; the post-merge run is the acceptance gate.
- The release run may skip the host suite when `.github/scripts/tree-validation-attestation.sh`
  proves this is the merge commit of a PR whose *identical tree* already passed
  `host-tests` and `app-build`. That is a validation transfer, not a waiver: any
  tree mismatch, missing check, direct push, or manual dispatch runs the suite.
- Exactly one workflow (`ios.yml`) covers pull requests and `main`; do not add a
  second validation workflow that duplicates its jobs.

## GitHub CLI only

Always use the `gh` CLI directly for every GitHub interaction (issues, PRs, comments, reviews, checks, runs, labels). Do not try any other GitHub integration or tool first on the assumption it might work here — it doesn't, and attempting it before falling back to `gh` wastes turns and time for no benefit.

## Test-driven development (TDD)

**TDD is this repository's required development method.** For every behavior
change, first write or strengthen the smallest focused automated test that fails
for the requested behavior; only then implement the production change until that
test passes. Keep the test at the lowest useful layer (normally a
`CadenceCore`/`CadenceFeatures` unit test). There is no automated UI flow — a
rendering or system-integration behavior that can't be covered by a headless
`swift test` needs the narrowest reliable manual/device check instead. Do not open,
update, or enable auto-merge for a PR with a known behavior change that lacks
its failing-to-passing regression, unless automatic coverage is genuinely
impossible and the PR documents the narrowest reliable manual/device check.

## Naming

- **Product name (user-visible):** Cladiron — Home title, About, App Store, on-screen copy, README.
- **Internal codename:** Cadence — repo, Xcode project, scheme, Swift package (`CadenceCore`), bundle ID, type names. Do NOT rename these.

## What this is
Cladiron: an open-source, privacy-first, iPhone-native **workout coach** (strength, endurance, yoga) built on the open `free-exercise-db-plusplus` project. The complete athlete app, including the Coach and planning, is free forever. Its prescriptions are driven by no-lab fitness tests the user administers themselves, and every recommendation cites readable, published science. Endurance is a supported second pillar for runners, cyclists and triathletes on iPhone, Apple Watch or Garmin: "good enough" without a subscription, not a social network. No accounts, no developer-operated server, no telemetry. The exercise database, annotations, and related tooling remain freely available for use by other applications; Cladiron application code is GPLv3-or-later with the Cladiron App Store Exception.

## Roadmap — adopted 2026-08-11

The **Cladiron Platform Spec v2.5** is a
removed historical planning document. The active roadmap and product scope are recorded
in this file and the code; the retired Trainer/client-sharing/Pro direction must
not be implemented.
Current direction, so you don't design against the wrong target:

- **Current shipped surfaces** — iPhone and embedded Watch, with future
  larger-surface work limited to the active roadmap and never introducing a
  second product or feature tier.
- **Single-user athlete app** — planning, coaching, execution, partner sessions,
  history, and export are free forever. Trainer mode, client sharing, Pro,
  trials, paywalls, and two-Apple-ID sharing are retired non-goals.
- **Endurance scope (2026-12-24)** — GPS on phone and Watch, splits/laps, totals,
  goals, race plans, gear, triathlon on phone and Watch, bike sensors, Strava/Garmin import.
  Garmin users are a priority: every goal and plan must count workouts that arrive
  from Apple Health or files. Non-goals: feeds, kudos, segments, route planning.
- **Supporter contribution** — the only purchase is the optional $29.99
  `guru.parso.workout.support.dev` consumable, which unlocks nothing and adds
  a Supporter badge.
- **Persistence unchanged** — SwiftData on-device, as shipped for the App Store
  submission. CloudKit mirroring is disabled; the spec follows the app here.
- **Execution unchanged underneath planning** — plans materialize through the
  shipped workout prescription seam. Preserve the DB++ 20-muscle accounting,
  collapsed/full-screen iPhone set-entry loop, performer-specific partner
  defaults/rotation, cardio, `HKWorkoutSession`, and durable idempotent
  WatchConnectivity reconciliation (spec Appendix AA).
- Naming: `CadenceCore` / `CadenceUI` internally, **Cladiron** user-facing.

When a phase ships, update the sections below — not the spec.

## HARD RULE: Every language, everywhere
`languages.json` is the one list of languages (nine today). The app, the App Store text
(`marketing/*.json`), the website and the screenshot tools must all cover it.
`scripts/check-language-coverage.py` and `check-localization-coverage.sh` fail CI when one
is missing, out of date, still English in a translated catalog, or written where it can never be
translated (a literal passed to our own `String` parameter: use `String(localized:)`); never weaken them. Edit only the English website pages in
`docs/`, translate new text in `marketing/site-i18n/`, then run `python3 scripts/build-site.py`.
Publish store text with the App Store Listing workflow, action `apply-all-languages`;
`check-languages` compares the live store and also runs every Monday.

## Monetization (as shipped)

The complete app is **free forever** — logging, history, Progress, Tests, export,
coaching, planning, and execution are never gated. StoreKit 2 contains one
optional consumable, `guru.parso.workout.support.dev`, priced at $29.99. A
successful contribution records Supporter status locally and displays a
Supporter badge; it unlocks nothing. There are no subscriptions, trials,
entitlements, paywalls, or Pro targets.

## Information Architecture (4 primary tabs plus system Search)
- **Today** (Home) — the date and current weather above the recommendation (never remove this row, nor Apple's Weather mark and link in it: Guideline 5.2.5), then Recent (up to four different strength, cardio or yoga workouts from the last 12 weeks, same tiles as Start, each opening its start page set up as it was; hidden without one), then strength/cardio/yoga/easy start controls, then Done today at the bottom (finished strength, cardio and yoga; hidden until there is one, one workout shown, several folded behind a count). When a workout is scheduled today, Home shows a compact Your Schedule Today card (its screen holds Start, Reschedule and Skip) with a secondary "Extra challenge" row that accounts for the schedule; otherwise it shows Recommended for You, whose strength workout comes from the same planner as Coach's Pick on the Watch (`HomeCoachPlan`). Custom routines and scheduled workouts update the same Calendar schedule in place.
- **Progress** — history, PR timeline, per-exercise trends, assessment trends, consistency heatmap, and the Tests entry point.
- **Calendar** — month view of one-off and repeating scheduled workouts with add/edit/reschedule/remove flows.
- **Settings** — exercise library, saved workouts, coach controls, transparency, sync, and app settings.
- **Search** — the iOS 18+ system search tab for the unified exercise catalog.

**Outdoor cardio rules (2026-12-25, from studying what runners like and dislike in other apps):** numbers come first and stay large, the route map sits below them and never shrinks them; place (Outdoors with GPS by default) and distance goal are on the start page itself; Pause is small, the screen can be locked, and moving on while paused is announced; halfway and goal reached are spoken; climb and descent show live and in the summary on phone and Watch (`ElevationChange`). **Heart rate** is a section on every start page, right above Start (`HeartRateStartSection`): a Use heart rate switch and source that stay as they were left, or Moderate/Vigorous (running vigorous, the rest moderate). There is no Connect Heart Rate page, Continue or Cancel. A strap connects while the page is open; the Watch at Start, because opening its app begins a workout there. Every start goes through `HeartRateSources.start`. Every start page is one page that opens with the mode picked last (a triathlon is always steady); its controls are green (`CadenceTheme.accent`), pink only marks cardio data. Get Ready has Skip and no Cancel, and is 10 seconds before every phone workout, intervals and swims included, from the one `settings.preWorkoutCountdown`. On the Watch, Connect strap sits right above Start on every cardio start page but Swim (`WatchStrapRow`): a connected strap replaces the wrist, which takes over whenever the strap is not connected or sends nothing for 15 seconds. A Watch heart rate not renewed for 15 seconds is gray, after 30 seconds it is gone, and each reading counts once in the average (`LiveHeartRateFreshness`). On the Watch, the full-face route map is the page after the numbers of any GPS workout; a tap opens it to move and zoom. Live phone maps move and zoom in place. Laps are shown with the normal numbers, never instead of them. Every option is on the preview itself: never add a Details, summary or review page between a choice and its workout, on phone or Watch, unless the owner asks for it. Home's first card keeps one reserved height, loading or ready.

## Current release (v1) — iPhone + embedded Watch app
The watch app **shipped 2026-07-17** (W1–W4: strength with partners, HIIT/Boxing, cardio suite, live wrist HR, Health save + phone sync); the W5 backlog (Resume, complication, routes) is deferred. v1 ships:
- Log **strength** workouts on the phone with **coaching** — the core loop.
- Run a **no-lab fitness test battery** whose baselines feed the coach.
- Read **steps** and ingest **Watch-recorded workouts + HR** from **HealthKit**. The coach also reads **HRV, resting HR, sleep, and bodyweight** (read-only, on-device) as a passive-readiness prior fused with self-report.
- Review history, PRs, trends, and assessment results.
- Follow **built-in programs** (5/3/1, PPL, 5x5, splits, calisthenics, Olympic).
Cladiron keeps the full training log on the iPhone in one local-only `Cladiron.store`; the Watch relays completed work through WatchConnectivity. There is no iCloud or CloudKit access in the shipping app — no entitlement, no CloudKit import, no cloud store, and no cloud UI. This is required by App Review Guideline 5.1.3(ii), which prohibits personal health information in iCloud. Pre-`Cladiron.store` installs (the legacy `default.store` and the interim Local/Sync pair) are copied into the single local store once at first launch. Data portability is a complete JSON **export/import** (full workout history + assessments + all preferences).

## Stack
- Swift + SwiftUI, **SwiftData** for the local store
- **HealthKit** (steps, workouts, HR, routes; HRV, resting HR, sleep, bodyweight for passive readiness — read-only, on-device)
- **On-device storage** via SwiftData; JSON export/import is the portable backup. No iCloud or CloudKit access.
- **CoreBluetooth** (chest-strap HRM `0x180D`; cardio-machine FTMS `0x1826`)
- **CoreLocation** (geofence + iPhone GPS), **CoreMotion** (activity class), **Swift Charts** (trends)
- Targets: watchOS 11+, iOS 27+ (owner, 2026-12-27: required for the glass effects and the latest on-device AI; do not lower it)

## Architecture (decisions already made — don't re-litigate without asking)
- **`CadenceCore` Swift package** holds the data model, Smart Start ranking, PR logic, and the export/import layer. Both app targets depend on it. Write logging logic ONCE here; it's headlessly testable with `swift test`.
- HealthKit has **no schema for sets/reps/weight** — the rich strength model lives in SwiftData locally. Only a *summary* `HKWorkout` is written back to HealthKit.
- **Live HR from the Watch requires an `HKWorkoutSession` on watchOS** (relayed to phone). The iPhone cannot stream the Watch's HR. The chest strap streams to the phone directly over BLE, no watch needed.
- **On-device persistence** via SwiftData. Health-bearing records stay local; the app has no iCloud entitlement or CloudKit code. **WatchConnectivity stays** for low-latency live handoff and durable Watch completion delivery. JSON export/import stays for off-platform portability, merging idempotently by id.

## Commands
- Core package: `swift build --package-path CadenceCore` / `bash scripts/ci-test.sh`
- App: open `Cadence.xcodeproj`; schemes are **Cadence** (iOS) and **Cadence Watch App**. The `.xcodeproj` is committed (created in Xcode, not generated).
- CLI build: `bash scripts/xcodebuild-safe.sh -project Cadence/Cadence.xcodeproj -scheme Cadence -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build`; use destination-based builds only — never pass a global `-sdk` override because the scheme embeds the Watch target.
- Local iPhone and Watch builds must run sequentially, never concurrently. The Watch target shares Xcode/DerivedData resources with the iPhone target; finish the iPhone build before starting the Watch build.
- Run host tests through `bash scripts/ci-test.sh` — the suite is all Swift Testing, which schedules itself concurrently by default; there is no serial/parallel mode to pick. Never overlap local package/Xcode jobs; independent CI jobs use separate runners/workspaces.
- Preserve `CadenceCore/.build` and repo-specific DerivedData across successful runs for incremental builds. Clean only for a diagnosed cache/toolchain problem or an explicit owner request; never remove unrelated projects’ caches. CI caches are scoped by toolchain, architecture, configuration/role, package inputs and commit.
- Real-device runs are required to test HealthKit — the simulator has no real Health data.
- **There is no simulator/UI test suite in this repo** (removed: this CI environment cannot boot simulators and crashes when anything tries to). Do not boot or run any simulator or simulator-based Xcode test unless the user explicitly requests it in the current task. Prefer the headless package tests, destination-based generic builds, and non-simulator guardrails by default.
- Git hooks (installed via `scripts/install-git-hooks.sh`): **pre-commit** runs only the host suite through `bash scripts/ci-test.sh` and never boots a simulator; **pre-push** runs no tests.
- **Set command timeouts for Git hooks:** allow at least **5 minutes (300 seconds)** for `git commit`, because the package suite can be lengthy; `git push` needs little time because pre-push runs no tests.

## Conventions
- Small, focused commits; one feature per branch; land every change via a PR with auto-merge enabled — never push to `main` directly (branch protection requires a PR plus the `validate` status check; a bare `git push origin main` is rejected by GitHub with `GH013`).
- Reference spec IDs in commits/PRs (e.g. "FR-1 strength logging", "FR-3 steps").
- Build the `CadenceCore` package first.
- Accessibility is not optional: VoiceOver labels + Dynamic Type on every new view (NFR-2). Phone text uses the theme grays and text colors (`textSecondary`, `textTertiary`, `attentionText`…), never the system `.secondary`/`.tertiary`, which are too faint in light mode; nothing keeps moving with Reduce Motion. The App Store page claims these, so keep them true.
- **Logic goes in `CadenceFeatures`, not in a `View`.** Views take a prepared
  state struct / view-model and render it; the logic is unit-tested in
  `CadenceFeaturesTests` (headless `swift test`). `CadenceFeatures` imports only
  Foundation + SwiftData + Observation — if an extraction wants a `Color`/`View`,
  return a semantic enum and let the view map it. There is no XCUITest suite —
  every behavioral coverage, iPhone and Watch, is a `swift test`.
  `scripts/check-test-pyramid.sh` (CI) enforces the other two: the import ban
  and the 400-LOC-per-Features-file budget (grandfathered large views may only
  shrink).

## HARD RULE: Every coaching output MUST cite science
Cladiron never makes a single recommendation, insight, warning, deferred decision, or
scoring rationale that isn't backed by cited, user-navigable scientific literature.
Every screen that surfaces coach output MUST display tappable citations:

- Use `CitationRegistry.citation(forId:)` to resolve string IDs to `Citation` objects.
- Render every citation with `CitationLink` (standard or `compact: true` for "The science >").
- Multiple citations on the same section MUST sit behind ONE "The Science" link to a multi-citation page (`CoachSourcesLink`), never several "The Science" links in a row.
- Never display raw citation IDs (e.g. `"parejaBlancoRecovery2020"`) to the user.
- If a new coaching output adds a `citationIds` field, it MUST be resolved and rendered in the UI.
- Citation tests must fail when a user-visible science claim references a missing ID.
- `CitationRegistry.all` and `docs/CITATIONS.md` must stay in sync — every ID in the registry
  must have a corresponding entry in CITATIONS.md explaining how it's used.

## HARD RULE: The coach suggests, it does not proscribe (NFR-8)
The user's stated schedule targets always win over auto-recovery. Recovery/lighter-day
outputs are advice *attached to* the plan (e.g. `PlannedSession.adviceNote`/
`recommendsLighter`), never a silent replacement of a requested session. Every coach
surface must leave an escape hatch (alternatives, full cardio picker, strength-anyway).

## HARD RULE: Transparency and user control
Always tell the user what Cladiron is doing, especially when work is automatic,
backgrounded, delayed, or changes stored data. Every non-trivial operation must
have a visible in-progress/result/failure state, plain-language explanation, and
a deeper explanation in Settings. Never create, import, sync, recompute, replace,
or apply something as unexplained "magic": the user must be able to understand
the trigger and inputs, edit the result where applicable, stop or cancel work
where the platform permits it, and retry, undo, restore, or redo it where that
operation is reversible. Coach proposals and plan mutations require explicit
review/apply; automatic refreshes may update ephemeral projections but must not
silently mutate an authored plan. If Apple controls an operation (for example,
private iCloud scheduling), say so honestly and provide the available retry,
diagnostic, export, or recovery path instead of implying a control the app does
not have.

## Workflow rules for Claude Code
- **STOP making changes the owner never asked for (owner, 2026-12-25, repeated).** The request is the whole scope. Before every commit, read the diff line by line against the owner's words: anything they did not ask for comes out. Never add a control, option or step to a page that has another job: the heart rate section only does heart rate, with no steady state/intervals choice.
- **Change only what the owner asked for.** No new pages, layouts, floating buttons or wording on the side. Reuse the existing page for a step the app already has (heart rate: `HeartRateStartSection`). If an audit turns up something else, report it and ask.
- **Automated issue-intake worker contract:** when running inside the non-interactive issue-to-PR workflow, save the requested source and test edits in the worktree; do not personally commit, push, or open the PR because the wrapper performs publication. Before responding, run `git diff --check`, report `git diff --name-only`, run required tests in the foreground (never background them), and audit the actual saved diff against the issue. A prose-only description is not a deliverable.
- **We do NOT use `current_status.md` to track status** (the file has been removed). Do not create or update it; derive state from the code, git history, and this file.
- For any non-trivial feature, **propose a plan first** (plan mode), wait for approval, then implement.
- **Test the requested behavior before and after implementation:** for every non-UI issue, first add or strengthen a focused automated test that fails for the reported defect, then make that same test pass with the implementation. If a behavior cannot be covered automatically, explain why in the PR and add the narrowest reliable alternative verification.
- **Perform a completion audit before committing a PR:** re-read the entire issue and compare every requirement and acceptance criterion against the actual diff and tests. Fix every gap found, then repeat the audit until no gaps remain. Do not commit, open, or update a PR while a known issue requirement is unaddressed.
- **Device behavior is the acceptance target, not compilation:** for every issue with a user-visible, Watch, HealthKit, performance, navigation, persistence, or lifecycle requirement, write an explicit device-verification checklist in the PR that follows the issue's exact reproduction path and expected result. Identify the precise TestFlight build containing the merge. If the post-merge release has not produced that build yet, the task is not done (see “Definition of done: a successful TestFlight build”). A green host test, simulator result, archive, or upload attempt never substitutes for this checklist.
- **Treat a reported failed device check as a failed delivery:** do not claim the issue is solved, close it, or leave it only `ready-for-qa` when its reported acceptance path still fails. Diagnose the mismatch, add a regression test where possible, repair the code, and repeat the issue-to-diff and device-checklist audits. A limitation that cannot be device-tested must be called out plainly with the unavailable device/service and the next verification owner; never present it as verified.
- **Auto-close on merge (reversed 2026-11-03):** generated PR bodies now use GitHub's closing keyword (`Closes #123`) for their marker-linked issue, so the issue auto-closes when the PR merges into main — this is a deliberate reversal of the prior "never auto-close" rule. This is *not* a substitute for human device verification: a `qa-failed` label on a closed issue causes the intake controller to automatically reopen it (removing `ready-for-qa`) and start a repair cycle before it is re-admitted, so the human-QA gate in the two rules above still holds — auto-close just means "believed done," not "verified."
- **TestFlight labels are a state machine, not a claim that a person tested it:** `testflight-uploaded` means Apple accepted the binary; `testflight-processing` means Apple has not finished processing; `ready-for-qa` means App Store Connect reports the exact build `VALID`; `testflight-distribution-confirmed` is additional API evidence of an assigned group; and `testflight-access-unverified` means the group lookup was unavailable or empty, not that the build cannot be installed. Never add `ready-for-qa` merely because an upload command succeeded.
- **Human QA belongs on the issue:** after installing the exact version/build, add the issue checklist result with device, OS, reproduction/acceptance path, and pass/fail. A failed device result starts a repair cycle; it must not be hidden by the TestFlight labels.
- **Issue traceability (every user-visible issue):** the PR must map each requirement → the real production entry point (the shipped coordinator/presenter/view, never a parallel test-only state machine) → the observable result → the regression that guards it → the issue's device checklist. Show failing→passing evidence for that regression, and finish with an issue-to-diff audit. Helper/refactor-only work must say it is **infrastructure** and cannot claim feature completion.
- **Hermetic harness:** `bash scripts/run-verification-harness.sh [--self-test]` runs `ProductionFlowHarnessTests` (real production types with injected Watch transport, clock, store and Health boundary; no network, signing, HealthKit hardware, or sleeps) once as an optional focused check; `--self-test` proves it fails when a production binding is removed. Failures print `[harness:<scenario>]` plus a trace artifact path (`HARNESS_ARTIFACT_DIR`). The normal package suite already runs these tests once; CI must not invoke the focused harness again. Extend its scenarios when touching those flows; it is not a prerequisite for other issues — each repair carries its own regression. Rendered-view/reflow checks are covered by `LiveWorkoutReflowGuardTests.swift` (a host `swift test` that statically scans the SwiftUI source tree for `minimumScaleFactor` regressions) and the device checklist.
- **QA labels:** `ready-for-qa` means delivered/eligible for QA; `qa-passed` / `qa-failed` are human-only states. A TestFlight upload never clears `qa-failed`; only a human result does.
- **Verify before declaring done:** run `swift test` / `xcodebuild` and report the result. Don't claim a feature works without a green build or a test. After merge, also watch the `iOS` run on `main`; only an accepted TestFlight build satisfies the definition of done.
- Scope investigations narrowly; ask before large refactors or new dependencies (this repo aims for zero proprietary deps — see NFR-6).
- When a design decision changes, update this file so it stays the source of truth.

## Dev methodology (plan → implement, phase by phase)
This is how large bodies of work (e.g. the field-testing redesign) are run. Mirror it.

**1. Plan to disk first, section by section.**
- For a big request, write design docs under `plans/<topic>/<date>/` — one file per
  section (`00-overview.md` = raw notes + principles + roadmap + cross-cutting
  decisions; then one file per feature area). Research (web, competitors, the
  existing code) *before* writing each section; ground every section in the real
  files it will touch.
- Each design section follows: problem → what the code does today → research
  signal → design (with ASCII mockups) → data-model deltas → implementation steps
  → testing → open questions.
- Capture every decision that needs the user in a **decision sheet**; once
  answered, record verbatim in `decisions.md`. Don't re-litigate settled
  decisions.
- A final section consolidates schema deltas, migration safety, and a **phased
  rollout table** (one branch+PR per phase, with dependencies).

**2. Implement phase by phase, one PR each.**
- Before starting a phase: update `current_state.md` (and this methodology if it
  changed) so progress is trackable, then begin.
- Branch per phase. If a phase depends on earlier un-merged phases, **stack** its
  branch on them (branch off the dependency, merge siblings in) rather than
  branching off `main` — keeps the dependency chain buildable. Independent phases
  branch off `main`.
- Logic lives in `CadenceCore` (pure, `swift test`-verifiable); UI is thin on top.
- Schema changes are **additive only** (optional/defaulted, no destructive
  migration) to keep the local store + older JSON exports working.
- **Verify, then commit/push/PR.** `swift test` is the reliable default gate
  (Mac toolchain), supplemented by generic destination-based builds and
  non-simulator guardrails. There is no simulator UI suite to run; report
  honestly which tests are real vs environment-flaky.
- Reference spec IDs (FR-x, field-testing §n) and end commits with the
  Co-Authored-By trailer.

## Post-task checklist (MANDATORY — NEVER skip after completing a task)
Once the work is verified (green build + tests), execute these steps in order.
**This checklist is NOT optional.** Every task MUST end with a commit, PR, and
auto-merge unless the user explicitly says otherwise.

**Always open a PR — never push to `main` directly.** Branch protection on
`main` requires a pull request plus the `validate` status check; a bare
`git push origin main` is rejected by GitHub itself (`GH013`, "Changes must be
made through a pull request" — confirmed by a direct push attempt on
2026-11-13). There is no local-merge-then-push shortcut for any task, no
matter how small.

1. **Audit plan vs implementation** — re-read the plan (if one exists) and check
   every acceptance criterion, data-model change, and UI requirement against
   the shipped code. Fix any discrepancies before committing.
2. **Update `current_state.md`** with what shipped, new test counts, and any
   intentional deviations from the plan.
3. **Update README** if the feature changes user-visible behavior, setup steps,
   or the high-level description of the app.
4. **Stage + commit** all changes with a concise, conventional-commit message
   (e.g. `feat: coach why-this-today + preference learning`). Include changed
   files and new files. Never commit before verifying.
5. **Push the branch** (`git push -u origin <branch>`), then `gh pr create` into `main`.
6. **Enable auto-merge** (`gh pr merge <PR> --auto --squash --delete-branch`) —
   do this without asking first. It only lands once the required checks pass,
   and the owner can always stop a PR by disabling automerge or saying so
   before it's opened.
7. **Monitor CI** on the PR (`gh pr checks <PR>`, or `gh run list --branch <branch> --limit 1`).
8. **After merge, monitor the post-merge release** (`gh run list --workflow ios.yml --branch main --limit 1`). Do not declare the task done until the `testflight-build` job succeeds and the build is uploaded. If it fails, hangs, or skips the upload, open a repair PR and repeat.
9. **Report the PR URL, CI status, and exact TestFlight version/build** to the user. “Merged” without a TestFlight build is an incomplete report.

## Automatic TestFlight crash intake

`TestFlight Crash Intake` polls Apple hourly and supports manual dry-run/backfill.
Owner-authored issues are atomically held with `tracking` until usable app crash
evidence is present. Existing controlled issue intake owns repair dispatch; crash
collection never grants CI-maintenance permission or sets human QA labels. The
bootstrap floor is 2026-10-18T20:53:31Z; overlapping scans continue picking up new
and delayed reports automatically. Only sanitized app-owned stack excerpts are
published. Use `TESTFLIGHT_CRASH_INTAKE_ENABLED` and
`TESTFLIGHT_CRASH_AUTOFIX_ENABLED` to control collection and release of new
issues. Already-running repairs need the existing pipeline stop procedure.


## App Store submission packet (Guideline 2.1)

Guideline 2.1 “Information Needed” rejections are usually a missing submission packet, not a code failure. Before submitting any build, complete every item below and put the answers in **App Review Information → Notes** (or attach the files):

1. **Physical-device screen recording** on the latest OS. Start at app launch and show the typical user flow. If applicable, include account sign-up/login/deletion, user-generated content/reporting/blocking, and the paid-content/feature flow. A simulator recording is not a substitute for the requested physical-device recording.
2. **Purpose and target audience**: the problem the app solves and the value it provides.
3. **Setup and access instructions** for every main feature, including demo credentials, sample files, and any required pairing/import steps.
4. **External services, tools, and platforms** used for core functionality: data providers, authentication, payments, AI/LLM services, etc.
5. **Regional differences**, or an explicit confirmation that behavior is consistent in every region.
6. **Authorization for protected third-party material** if the app uses licensed content or operates in a regulated industry.

Also:
- Submit every **In-App Purchase** in the same submission as the app. The first IAP must not be left in `READY_TO_SUBMIT`; confirm the IAP item is `READY_FOR_REVIEW` and the product is `WAITING_FOR_REVIEW` after resubmitting.
- Screenshots must show the app in use (Guideline 2.3.3), not title art, a login page, or a splash screen.
- Test the exact submitted build on every supported physical device before submitting.
- Never leave a placeholder such as `[PASTE LINK HERE]` in the Notes field. Replace it with the real link/credentials before resubmitting.

Cladiron specifics:
- On-device strength/cardio training app; no account/login/UGC.
- External services: HealthKit, WatchConnectivity, ActivityKit, CoreBluetooth, StoreKit, and the pinned free-exercise-db-plusplus package. No third-party server, ads, analytics, or cloud AI.
- Coaching is a deterministic on-device rule engine, not AI.
- Only IAP: optional one-time $29.99 Supporter contribution; it unlocks nothing and only adds a Supporter badge. All features are free.
