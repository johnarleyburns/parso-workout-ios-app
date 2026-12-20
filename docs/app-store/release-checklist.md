# Cladiron App Store Release Checklist

Use this checklist for the first public App Store v1 submission.

## Code Readiness

- App Store submission is local-only: the app has no iCloud entitlement and no
  CloudKit code or UI. Keep it that way unless a health-data-separated sync
  design lands (Guideline 5.1.3(ii)).
- Delete the legacy CloudKit container `iCloud.guru.parso.cladiron.sync` (or
  its health-bearing record types) in CloudKit Console before public
  submission so no previously mirrored health data remains in iCloud.

### 1184 recovery build (removed)

Build 1186–1194 carried a temporary read-only iCloud import to recover history
lost in the 1184 update. It has been removed: no `CLOUDKIT_RECOVERY_BUILD`
marker, no `CloudKitRecovery`, no `StoreAudit`, and no iCloud entitlement. The
recovery path and its outcome are recorded in
`docs/app-store/incident-1184-recovery.md`.

Before submission, confirm on a clean checkout:

- `git ls-files | grep CLOUDKIT_RECOVERY_BUILD` returns nothing;
- no entitlement file contains `com.apple.developer.icloud`;
- `scripts/check-release-safety.sh` passes without the marker.
- All four privacy manifests (iPhone, Watch, phone widgets, Watch widgets)
  declare `CA92.1` + `1C8F.1` UserDefaults reasons; the phone manifest declares
  FileTimestamp `C617.1` + `3B52.1`; the Watch manifest declares SystemBootTime
  `35F9.1`.
- The phone `Info.plist` has no `NSAlarmKitUsageDescription` (rest alarms were
  removed; rest completion is in-app timer + haptic only) and the Watch
  `Info.plist` has `NSBluetoothAlwaysUsageDescription`; stale microphone, speech,
  and AlarmKit catalog keys are gone.

## Identifiers, provisioning, and certificates after removing iCloud

Do this once in the Apple Developer portal and CI before the first local-only submission:

- App ID `guru.parso.ios-workout-app`: remove the **iCloud/CloudKit** capability
  and the `iCloud.guru.parso.cladiron.sync` container association.
- Regenerate the **App Store distribution provisioning profile** for that App ID
  and replace the CI secret `PROVISIONING_PROFILE_BASE64`. The Apple
  Distribution certificate, APNs key, App Store Connect API key, Watch/widget
  profiles, App Group, bundle IDs, HealthKit capability, and StoreKit product
  do not need to change.
- In CloudKit Console / App Store Connect, delete the legacy container
  `iCloud.guru.parso.cladiron.sync` (or its health-bearing record types) after
  removing it from the App ID. This removes previously mirrored data from
  iCloud; local device data is unaffected.
- If a CloudKit management token (`~/.cloudkit-management-token`) was used for
  the old schema check, revoke/rotate it. That check has been removed from the
  repo.

## App Store Connect

- Create or confirm the app record:
  - App name: `Cladiron`
  - Bundle ID: `guru.parso.ios-workout-app`
  - Platform: iOS
  - SKU: `cladiron-ios-v1`
  - Price: Free
- Fill App Information from `docs/app-store/metadata.md`.
- Upload final screenshots from `docs/app-store/screenshots/{iphone,ipad,watch}/{light,dark}/`
  using the screenshot storyboard in `docs/app-store/metadata.md`. Include at
  least one Apple Watch screenshot (required — the archive embeds a watchOS app)
  and the iPad screenshots the universal target requires. Prefer the dark set
  for the primary slots and keep the light set for the light-appearance slots.
- Set App Privacy to `Data Not Collected`.
- Confirm the privacy policy URL is live and accurate:
  `https://johnarleyburns.github.io/parso-workout-ios-app/privacy.html` (published from this repo's
  `gh-pages` branch). Remove stale iCloud/microphone claims; this build stores
  training data on device and does not use the microphone.
- Add review notes from `docs/app-store/metadata.md` (the guideline 2.1
  submission packet is in the `## Review Notes` block). Apply them with the
  `App Store Listing` workflow action `submission-metadata`.
- Set Content Rights to `USES_THIRD_PARTY_CONTENT` (free-exercise-db is CC0;
  Wikimedia imagery is CC BY-SA and attributed in Settings → About).
- Confirm no demo account is required.
- Align the editable App Store version string with the latest valid TestFlight
  build's marketing version (`1.1.<build>`) and attach that build. The
  `App Store Listing` workflow action `sync-version` does both; it never submits
  for review.
- Run the `App Store Listing` workflow action `audit`. Submission readiness
  requires `failures=0 warnings=0`; the remaining `manual=2` items (App Privacy
  answers and Paid Applications agreement/banking/tax) must be confirmed in
  App Store Connect. Do not submit until every physical-device checklist item
  and the Guideline 2.1 screen recording are complete.

## In-App Purchases

- Ensure the Paid Applications agreement, banking, and tax forms are active.
- Create one consumable IAP (unlock nothing):
  - `guru.parso.workout.support.dev` - Contribute to development - $29.99
- Add the English localization matching `Cadence/Cadence.storekit`.
- Add the App Review screenshot using a supported screenshot size (the committed
  `docs/app-store/iap-review-screenshot.jpg` is a 640×920 opaque JPEG cropped
  from the real Settings capture showing the contribution card). Upload it with
  the `submission-metadata` workflow action; App Store Connect rejects large
  modern-phone screenshots for some IAP review fields.
- Add IAP review notes from `docs/app-store/iap-review-note.txt` (the
  contribution is optional, all app features remain available without purchase,
  and a successful purchase only adds the Home Supporter badge). The
  `submission-metadata` action applies both the screenshot and the note.
- Set the contribution price schedule to $29.99 (base territory USA) with the
  `App Store Listing` workflow action `update-iap-price`; it updates the live
  IAP price schedule and never submits the app or IAP for review.
- Attach the contribution IAP to the first app version before submission.

### App Review note — optional contribution

The complete app is usable without purchase, including planning, coaching,
logging, history, export, and Watch execution. The Support Cladiron screen is
reachable from Settings and Home. A successful $29.99 contribution only records
supporter status and displays a Supporter badge on Home; it unlocks nothing.

## Screenshot Data

Seed screenshots with realistic data:

- Coach's Pick with a clear reason and at least one ruled-out alternative.
- Strength session with previous set context and a PR or near-PR.
- Progress dashboard with non-empty trends.
- Citation detail opened from a coach output.
- Backup & Restore or About privacy section.
- Support Cladiron screen with products loaded.

Do not show:

- Debug launch arguments or test identifiers.
- Placeholder product unavailable state in the final screenshot set.
- Medical claims or guaranteed outcomes.

Watch screenshots must be captured from the real watch UI (watchOS simulator or
device), per the storyboard in `docs/app-store/metadata.md`.

## Post-Approval Smoke Test

- Install the live App Store build on a clean device.
- Confirm onboarding, Health permissions, logging, export, and support screen.
- Confirm the live contribution IAP loads and the purchase path reaches Apple's
  sheet without changing feature access.
- Confirm Settings → Training → Restrict Equipment starts with every item
  checked; toggling only dumbbell + bench excludes barbell, rack, pull-up, and
  cable movements from Home suggestions, Workout Plan regenerate/Add Exercise,
  live Workout Add/Suggest, and Find; Reset restores everything.
- Confirm the close toast is announced by VoiceOver and does not block the
  underlying screen.
- Confirm each equipment row shows a catalog exercise count, the info circle
  opens the equipment sheet with a back arrow and exercise list, and each
  exercise info circle opens the localized how-to detail.
- Confirm Clear all equipment unchecks every item while bodyweight/floor work
  remains available, and Reset restores every item.
- Confirm Settings shows Coach says enabled by default and the on-device-only
  privacy note; turn it off and confirm Home, Plan, Workout, Workout Summary,
  and Cardio never calculate or show Coach says.
- Confirm Coach says has a plain “Coach says” section title with no icon or gray
  styling, uses the smaller four-line body on every surface, and opens the full
  message when tapped. Confirm Home and Progress reuse the daily cache and
  refresh after a completed workout.
- Confirm the generated copy names the actual exercises, loads/reps, next
  exercise or weekly gap; it never contains “Coach says”, canned copy, or generic
  “session completed” filler. Strength copy acknowledges the just-finished set
  and gives the next set/exercise or the finished-workout action. Summary copy
  never asks for another set or phase. Cardio refreshes at least every 30
  seconds or per interval phase.
- Force the model to be unavailable and confirm the card says “Coach currently
  unavailable. Try again later.” within eight seconds instead of showing
  preloaded text; confirm tapping retries.
- Confirm VoiceOver announces the section title and full message and Reduce
  Motion receives the complete text immediately.
- Confirm the Supporter badge toggle appears for Supporters, defaults on, hides
  the badge without changing Supporter status, and persists across launches;
  confirm the Home Supporter label uses the smaller caption size.
- Confirm Progress shows Coach says below the Progress title and above the
  selected section, and that it names the selected section’s lift/streak/test/
  PR/intensity/readiness data.
- Confirm the first set editor opens immediately with no multi-second blank
  screen, and the live Workout overflow menu does not flash while timers run.
- Switch the device to a non-English supported language and confirm the new
  menu/screen copy, DB++ equipment labels, exercise names, and instruction detail
  use localized content with English fallback.
- Confirm the App Store listing does not mention any deferred feature.
