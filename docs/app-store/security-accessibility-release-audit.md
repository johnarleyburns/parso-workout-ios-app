# Security, Accessibility, and App Store Release Audit

Audit date: 2026-11-30 (DB++ 1.20 / Restrict Equipment / Coach says update)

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
- Added the iPhone FileTimestamp (C617.1) and DiskSpace (E174.1) required-reason
  declarations plus the Watch SystemBootTime (35F9.1) declaration.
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
