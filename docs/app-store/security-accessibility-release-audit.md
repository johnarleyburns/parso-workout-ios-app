# Security, Accessibility, and App Store Release Audit

Audit date: 2026-12-15 (App Store submission readiness)

## 2026-12-19 — Rest-alarm removal follow-up

- Removed the AlarmKit rest-complete alarm feature (`RestAlarmCoordinator`,
  `RestAlarmPlanner`, the `.alarm` setting, and the Settings picker). Rest
  completion is the in-app timer plus haptic only. Legacy `"alarm"` preference
  and export values decode safely to `inAppOnly` without discarding user data.
- Removed `NSAlarmKitUsageDescription` from the phone `Info.plist` and
  `InfoPlist.xcstrings`; `scripts/check-release-safety.sh` now fails if the
  unused permission is ever reintroduced.

## 2026-12-15 — App Store submission-readiness audit fixes

- **Permission prompts:** added `NSAlarmKitUsageDescription` to the phone
  `Info.plist` (RestAlarmCoordinator uses AlarmKit on iOS 26.1+) and
  `NSBluetoothAlwaysUsageDescription` to the Watch app `Info.plist`
  (WatchHeartRateBLE scans for chest-strap heart-rate monitors). Both keys have
  localized entries in the phone/Watch `InfoPlist.xcstrings` catalogs; stale
  microphone and speech-recognition catalog keys were removed because the app
  uses speech synthesis only and never records or transcribes audio.
- **Privacy manifests:** the phone manifest now declares both FileTimestamp
  reasons: `C617.1` for StoreRecovery reading modification dates inside the
  app's own container and `3B52.1` for JSON/FIT imports reading the size of
  user-picked files through the document picker. The documentation's DiskSpace
  `E174.1` claim was removed because no DiskSpace API is used. All four shipped bundles
  (iPhone, Watch, phone widgets, Watch widgets) now declare both UserDefaults
  reasons `CA92.1` (standard defaults) and `1C8F.1` (app-group defaults used by
  widget/Watch snapshots). The Watch SystemBootTime reason remains `35F9.1`.
- **Release guardrail:** `scripts/check-release-safety.sh` now lints and checks
  the Watch widget Info.plist and privacy manifest, validates the new permission
  purpose strings, requires `CA92.1` + `1C8F.1` in every privacy manifest, checks
  `C617.1` + `3B52.1`/`35F9.1`, rejects unused DiskSpace declarations, and
  rejects stale microphone/speech catalog keys.
- **App Store Connect readiness:** added `submission-metadata` and
  `sync-version` workflow actions for pre-submission listing fixes. The live
  audit now checks that the editable App Store version string and attached
  build match the latest valid TestFlight build (`1.1.<build>`), that the latest
  valid build is attached, that App Review notes contain the Guideline 2.1
  submission packet, that content rights declares `USES_THIRD_PARTY_CONTENT`
  (licensed free-exercise-db/Wikimedia content is attributed in About), and
  that the contribution IAP has a complete review screenshot and review note.
  No submission to App Review is performed by these actions.
- **Contribution IAP:** committed a 640×920 opaque JPEG review screenshot
  generated from the real Settings capture (`docs/app-store/iap-review-screenshot.jpg`)
  and the IAP review note (`docs/app-store/iap-review-note.txt`).
- **Manual owner gates still required:** confirm App Privacy answers (`Data Not
  Collected`), the Paid Applications agreement/banking/tax are active, record
  the physical-device walkthrough required by Guideline 2.1, and test the exact
  submitted build on physical iPhone/iPad/Watch before submitting.

Audit date: 2026-12-08 (Home Observations + main-actor performance)

## 2026-12-08 — Home Coach says observations, main-actor audit, and Watch rest capture

- **Home Coach says:** the phone Home card now supplies only the currently
  applicable Observations. The weekly status report, PR digest, planned-session
  count, and training-days-left facts are removed. The model cannot state how
  many sessions remain; a post-generation gate rejects “sessions remain /
  sessions left / training days left” when no Observation supplied that phrase.
  `WeeklyPlanRemainingPresenter` and the weekly session-count fact were deleted.
- **Goals copy:** the Weekly Goals stepper now reads “Target sets per muscle
  group” in every catalog locale. Credited-set accounting is explained in the
  footer only.
- **Performance:** added a main-actor audit covering all annotations in the
  phone, Watch, and shared sources. Home no longer builds a 12-week PR digest on
  the main actor, the Rep scheme menu is equated so unrelated live-workout
  updates cannot rebuild its presentation, and the Watch’s This Week, Muscle
  Groups, and My Workouts pages stay unbuilt until visible. See
  `docs/architecture/main-actor-audit.md`.
- **Workout UX:** Add Exercise uses Find’s recent/frequent/common landing
  layout; the workout page button no longer draws a “+”; the next-set dock has a
  smaller corner radius and opens the Add Set sheet when tapped outside Log Set.
- **Home toolbar:** the custom glass was removed inside the iOS 26 toolbar item,
  leaving the system’s single capsule instead of two concentric glass rings.
- **Screenshots:** the Watch rest timer is captured from the real post-set rest
  screen and published to the website. The screenshot workflow can refresh a
  single device and appearance; this batch refreshed English iPhone-dark only,
  plus the new Watch rest frame. No other locale or theme was recaptured.
- **Privacy:** the Observation summary still runs only through Apple’s on-device
  Foundation Model, with no network path, and remains off when Coach says is
  disabled. No new permissions, identifiers, or telemetry were added.

## 2026-11-30 — Specific Coach says, Progress coaching, and workout polish

- **Home Coach says:** uses a 12-week PR/trend/highlight digest, leads with a
  recent win instead of a zero-cardio restatement, and caches the generated copy
  for the day. A completed workout changes the context key and refreshes it
  immediately.
- **Progress Coach says:** appears below the Progress title and above the
  selected section, with facts for lifts, consistency, tests, PRs, intensity,
  effort, or readiness.
- **Workout/summary correctness:** the live context is scoped to the current
  session, acknowledges the just-finished set, and names the next set/exercise
  or finished-workout action. Summary copy is explicitly post-workout and cannot
  ask for another set or phase.
- **Performance:** the set editor no longer synchronously scans workout history
  on open; the live Workout toolbar uses separate, non-animated toolbar items so
  the overflow menu does not flash under timer updates.
- **Presentation:** every Coach says body is smaller and four lines, and the Home
  Supporter label uses the smaller caption size.

## 2026-11-30 — Coach says, Supporter badge, and equipment detail

- **Privacy:** Coach says uses only Apple Foundation Models on device. It has no
  network path and is disabled before any calculation when the Settings toggle
  is off. No prompts, results, or health data leave the device. App Privacy
  remains **Data Not Collected**.
- **User control:** Coach says is enabled by default and can be disabled in
  Settings. The Supporter badge can be hidden independently while Supporter
  status is retained. Equipment has both Reset (all checked) and Clear all
  (all unchecked).
- **Accessibility:** TypewriterText respects Reduce Motion and VoiceOver and
  exposes the complete text as one accessibility label. Equipment info controls
  use 44pt targets, back navigation, and descriptive exercise info buttons.
- **Content:** Coach says prompts are bounded to on-screen facts, require exact
  exercise/weight/rep/round details, forbid invented PRs or medical advice, and
  strip any “Coach says” label. The live strength card computes its insight in
  Swift and always shows that deterministic line; the model may only reword it,
  and a reword that invents a number is rejected. The model has a twelve-second
  timeout; the non-live surfaces show an honest unavailable message, never
  canned or preloaded coaching copy. The card title matches the app’s section
  headers and tapping opens the full message.
- **Manual gate:** verify Coach says on an Apple Intelligence-capable device and
  confirm the off state never calculates; verify the badge toggle, equipment
  info sheets, and counts on the TestFlight build.

## 2026-11-30 — Global equipment restrictions and localized exercise content

- **Privacy:** settings remain in on-device `UserDefaults`; the new exclusion
  list is included only in the user-initiated JSON export. No account, network,
  telemetry, new permission, or new required-reason API was added. App Privacy
  remains **Data Not Collected**.
- **App Review:** Restrict Equipment is a local preference with no special
  access, login, purchase, or location/health requirement. The app remains
  local-only; no iCloud entitlement or CloudKit path was reintroduced.
- **Localization:** the new menu, screen, count, reset, search, helper, footer,
  and toast strings are present in the app's eight non-English UI locales.
  Exercise names, equipment labels, and instructions use the bundled DB++
  translations for all 14 non-English content locales with locale → base
  language → English fallback. The build performs no runtime translation.
- **Accessibility:** Restrict Equipment uses standard toggles with localized
  labels, an announced close toast, non-blocking hit testing, Dynamic Type-safe
  wrapping, and standard navigation/menu labels. The accessible reset action and
  per-item identifiers are present.
- **Content risk:** DB++ instructions/equipment labels are machine translated and
  marked provisional upstream. They are presented as bundled content, not
  native-reviewed; English fallback remains available. No medical claims were
  introduced.
- **Manual gate:** verify VoiceOver announcement, large Dynamic Type, dark mode,
  and a non-English system language on the TestFlight build before submission.

Audit date: 2026-09-24

## Corrected in the app

- Added privacy manifests to the Watch app and widget extension. Each bundle
  declares no tracking and its UserDefaults required-reason API use.
- Removed the unused iPhone Motion usage description. The app does not import
  Core Motion or request motion authorization.
- Added a 256 MiB encoded-import limit and a matching 256 MiB gzip inflation
  limit. The limit applies before decoding, to file imports, and to the legacy
  recovery asset path.
- Preserved accessible labels on the high-frequency icon-only workout controls
  (minimize/close/delete/rename/save-to-Health, partner management, and volume
  warnings).
- Added `scripts/check-release-safety.sh` to the local guardrails and CI. It
  validates shipped plist/privacy-manifest files, required purpose strings,
  export-compliance metadata, absence of the unused Motion permission, and
  tracked credential-like files.
- Disabled CloudKit mirroring for the submission build and removed the iCloud
  entitlement so HealthKit-derived workout data is never written to iCloud
  (Guideline 5.1.3(ii)). Settings, Transparency, and About now describe
  on-device storage and export/import.
- Added the iPhone FileTimestamp reasons (`C617.1` for app-container metadata
  and `3B52.1` for document-picker imports; no DiskSpace APIs are used) plus
  the Watch SystemBootTime (`35F9.1`) declaration. (The manifest dropped
  `C617.1` until the 2026-12-15 correction above.)
- Added `NSLocationAlwaysAndWhenInUseUsageDescription` and request Always only
  when an outdoor workout starts; removed the unused `remote-notification`
  background mode.

## Manual release gates

- Run the real-device HealthKit, Bluetooth HR, GPS, Watch, StoreKit,
  export/import, and accessibility field tests in the release checklist.
  Generic builds cannot prove hardware authorization or sensor behavior.
- Capture final iPhone and Watch screenshots without debug seed data and verify
  the App Store Connect age rating, privacy answers, support URL, privacy URL,
  and contribution metadata.

## Resolved — App Review 5.1.3(ii) health-data policy

The shipping app previously mirrored its rich workout model, including
fitness/health measurements, through the user's private CloudKit database. App
Review Guideline 5.1.3(ii) prohibits storing personal health information in
iCloud.

**Resolution for the App Store submission:** the phone opens one local-only
`Cladiron.store`; the iCloud entitlement, CloudKit code, settings copy, and
diagnostics screen are removed. The Watch continues to sync to the phone over
WatchConnectivity. JSON export/import is the portable backup path.

Before public submission, delete the legacy CloudKit container
`iCloud.guru.parso.cladiron.sync` (or its health-bearing record types) so data
mirrored by earlier builds is removed from iCloud. Re-enabling cross-device
sync requires a health-data-separated design first; do not simply turn the
single-store mirror back on.
