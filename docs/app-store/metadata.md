# Cladiron App Store Metadata

Source of truth for the first public App Store listing. Keep this file aligned
with in-app copy, `README.md`, and `docs/REQUIREMENTS.md`.

## Positioning

Primary audience: science-minded, self-coached iPhone lifters who want evidence,
privacy, and data ownership.

Core promise:

> An open-source, privacy-first workout coach that explains every workout with cited
> sport science.

Differentiators:

- Cited coaching: every recommendation links to published training research.
- Private by design: no account, no ads, no telemetry, and no developer-operated server; your log stays on your device with full export/import.
- Strength-first: fast set logging, PR context, routines, and progress trends.
- Works with the gym you have: a global Restrict Equipment checklist keeps workout suggestions, regeneration, Add Exercise, swaps, and Find within the equipment you actually have — including hotel rooms and apartment gyms.
- On-device Coach says: short typewriter-style progress and encouragement messages use Apple Foundation Models locally. The feature can be turned off in Settings; nothing is sent to an external provider.
- Companion Apple Watch app: phone-free strength (with partner rotation),
  HIIT/boxing rounds, and a full cardio suite (run, walk, cycle, swim, rowing)
  with live wrist heart rate; every watch workout saves to Apple Health and
  is relayed back to the phone.
- Complete free app with one optional contribution: the tracker, history,
  analytics, coach, planning, execution, and export are available without
  purchase. A successful $29.99 contribution only adds a Supporter badge.

Monetization boundary (binding — keep copy aligned):

- Free forever: logging, history, PRs, trends, assessments, routines, Apple
  Health import/write, JSON export/import, coach generation/review, planning,
  autoregulation, and execution. The optional contribution unlocks nothing;
  it only records Supporter status and shows the Home badge.

Runners and triathletes (secondary audience): people on free Strava or with a
Garmin who want their training data and race plans without a subscription. The
comparison with Strava, including what Strava does better, lives on the website
(`docs/index.html#runners`, German and Chinese alike). Update all three together
and recheck Strava's public features first.

Avoid:

- Comparisons with, or rankings against, other apps in App Store text, and other
  companies' names in keywords. "Imports Strava archives" and "Garmin users" state
  compatibility and are fine.
- Claims that imply medical advice, diagnosis, treatment, or guaranteed results.
- Claims that imply generative AI, cloud AI, or a black-box model.
- Claims that imply cloud sync, social feeds, or nutrition coaching. The App
  Store submission build is local-only; use "on-device" and "export/import", not
  "iCloud" or "sync".
- "Donation" language for in-app purchases. Use "support" or "contribute".

## App Store Fields

App name:

```text
Cladiron: Workout Coach
```

Subtitle:

```text
Science-Based Gym, Run & Yoga
```

Promotional text (≤170 chars, editable without re-review):

```text
Know what to train today, and see the study behind it. Strength, running, triathlon and yoga in one app: no subscription, no account, no ads.
```

Keywords (≤100 chars, comma-separated, NO spaces; do not repeat "strength"/"coach"
— already indexed via the subtitle):

```text
workout,gym,fitness,weightlifting,hypertrophy,powerlifting,tracker,RPE,1RM,routine,program,PR,RIR
```

Category:

```text
Health & Fitness
```

Age rating:

```text
4+ — no objectionable content, unrestricted web browsing, purchases with
real-money gambling, or user-generated public content. External links open in
Safari.
```

Content rights (App Store Connect: `USES_THIRD_PARTY_CONTENT`):

```text
Exercise data and imagery come from free-exercise-db (CC0/public domain);
free-exercise-db-plusplus annotations and tooling retain their repository
licenses; Wikimedia imagery is attributed in Settings → About. No third-party
content is presented as Cladiron-owned.
```

Export compliance:

```text
ITSAppUsesNonExemptEncryption = false. The app uses only Apple-provided
networking for user-initiated links and local WatchConnectivity/HealthKit;
there is no custom or non-exempt cryptography.
```

App price:

```text
Free (with one optional $29.99 development contribution)
```

In-app purchases:

```text
Contribute to development — $29.99 (consumable; optional; unlocks nothing)
```

IAP App Review information:

- Screenshot: `docs/app-store/iap-review-screenshot.jpg` (640×920 opaque JPEG
  from the real Settings contribution card)
- Review note: `docs/app-store/iap-review-note.txt`

Support URL (required — a real help/contact page):

```text
https://github.com/johnarleyburns/parso-workout-ios-app/issues
```

Marketing URL (optional):

```text
https://www.parso.guru
```

Copyright:

```text
2026 John Arley Burns
```

## App Description

```text
Know what to train today, and why. Cladiron is a workout coach for strength, running, cycling, swimming and yoga, on iPhone and Apple Watch. Every recommendation shows the published research behind it.

THE COACH
Cladiron reads your logs and turns them into a plan. It builds and reviews your program, prescribes exact sets and reps, autoregulates from logged performance and recovery, plans deloads, and cites the research behind every call.

FREE, FOREVER
The full tracker is free with no ads, no account, and no tracking. Unlike subscription trackers, the complete tracker is open source and keeps your data on your device:
- Fast per-set logging: weight, reps, RPE, notes, and last-time recall
- PR detection and per-exercise trends
- Estimated 1RM, weekly volume vs. evidence-based landmarks, consistency
- Built-in routines: full-body, upper/lower, push/pull/legs, 5x5, calisthenics, Olympic
- Restrict Equipment for hotel rooms, apartments, and small gyms: only use what you have
- Strength and cardio assessments with cited protocols
- Apple Health import (steps, heart rate, Apple Watch workouts) and summary write-back
- Companion Apple Watch app: phone-free strength, HIIT/boxing rounds, and cardio (run, walk, cycle, swim, rowing) with live wrist heart rate
- Full JSON export/import so your data stays portable and can move to a fresh install
- Live coach insights: Cladiron continuously reads your logs and tells you what it notices about your training — free

RUN, RIDE, SWIM
- Pick a goal before you start (5K, 10K, half and more), then see your route, the distance left and about how long it takes. Halfway and the finish are spoken
- GPS runs, rides and open-water swims from iPhone or Apple Watch: splits, laps, moving time, climb and pace charts
- Triathlon mode on iPhone and Apple Watch with timed transitions
- Weekly distance goals, best 1K to half marathon, shoe and bike mileage
- Race plans from 5K to marathon and triathlon, with cited research, added to your calendar only after you review them
- Garmin users: workouts arrive through Apple Health; open FIT files for the map, or import your full Garmin history. Strava archives import too

YOGA
- Guided routines with a picture and a timer for every pose
- Build your own routines from the pose library

PRIVACY BY DESIGN
- No account, no ads, no telemetry, no developer-operated server; all training data stays on your device
- Health, Bluetooth, and Location data stay on your device

APPLE WATCH INCLUDED
Train phone-free from your wrist: strength with partner rotation, HIIT and boxing rounds, and cardio (run, walk, cycle, swim with lap counting, rowing). Live heart rate streams from the wrist, workouts count toward your Activity rings, and completed sessions are relayed back to your iPhone automatically.

Cladiron's fitness tests and training recommendations are general educational coaching guidance, not medical advice, diagnosis, or treatment. Consult a qualified professional before starting or changing an exercise program.

—
Optional contribution:
- Contribute to development — $29.99, one-time consumable
The contribution is processed by Apple, unlocks nothing, and only adds a Supporter badge to Home after a successful purchase.
Screenshots: https://johnarleyburns.github.io/parso-workout-ios-app/#screens · Website: https://johnarleyburns.github.io/parso-workout-ios-app/ · Source: https://github.com/johnarleyburns/parso-workout-ios-app
Privacy Policy: https://johnarleyburns.github.io/parso-workout-ios-app/privacy.html
Terms of Service: https://johnarleyburns.github.io/parso-workout-ios-app/terms.html
```

## What's New

Runner and triathlete update:

```text
For runners and triathletes: phone-free GPS routes on Apple Watch, splits, laps and pace charts, triathlon mode with transitions, weekly distance goals, race plans with cited research, best times, shoe mileage, and imports from Garmin and Strava. All free.
```

Initial release:

```text
Cladiron launches as an open-source, privacy-first strength app for iPhone and Apple Watch: fast logging, PRs, progress trends, Apple Health import/write, assessments, routines, a phone-free Watch app (strength, HIIT, cardio with live wrist HR), cited coach planning, equipment-aware suggestions for restricted gyms, on-device Coach says messages, and full export/import — all free. An optional $29.99 contribution supports development and unlocks nothing. Cladiron is released under GPLv3-or-later with the Cladiron App Store Exception and built on the open free-exercise-db-plusplus project; its exercise database, annotations, and related tooling remain freely available for use by other applications under their own license.
```

## Screenshot Storyboard

Use seeded, credible workout data. The published matrix is dark-first, with a
complete light set alongside it. Do not show debug text or placeholder values.
Native-resolution sources live in `docs/app-store/screenshots/{iphone,ipad,watch}/{light,dark}/`;
the website uses the 900×1947 WebP copies in `docs/assets/`.

1. Coach's Pick
   - Caption: `Know what to train today`
   - Show: Home with Coach's Pick, weekly plan context, and Start button.
2. Why This Today
   - Caption: `Every recommendation explains why`
   - Show: what was done, what was ruled out, and next eligible time.
3. Strength Logging
   - Caption: `Fast set logging with PR context`
   - Show: set entry, last-time hint, PR/previous performance.
4. Progress
   - Caption: `Track strength, volume, and consistency`
   - Show: e1RM trend, volume landmarks, or progress dashboard.
5. Science Citations
   - Caption: `Published research behind every insight`
   - Show: citation detail or "The science" link from a coach output.
6. Privacy + Export
   - Caption: `No account. On-device. Export anytime.`
   - Show: Backup & Restore / About privacy section.
7. Programs
   - Caption: `Built-in routines with cited rationale`
   - Show: routine browser or plan editor.
8. Restricted gym
   - Caption: `Train with the equipment you have`
   - Show: Settings → Training → Restrict Equipment with all items checked, then a hotel-style selection (dumbbells + bench).
9. Support
   - Caption: `Privacy-first and ad-free, with optional support`
   - Show: Support Cladiron screen with StoreKit local products.

Apple Watch screenshots (required — the archive embeds a watchOS app; App Store
Connect will not submit without at least one Apple Watch screenshot):

1. Watch Quick Cardio — large live BPM/zone and the lap counter.
2. Optional: Watch strength set entry and a HIIT round timer when a bootable
   watchOS simulator is available on the capture host.

## Review Notes

```text
Screen recording attached: physical iPhone, build 1381; build 1386 only corrects translations and wording. No account or login is needed. It shows app launch, a strength workout, an outdoor walk with GPS, yoga, calendar, progress, the optional $29.99 contribution (a test purchase) and About.

Cladiron is an open-source, privacy-first workout coach for iPhone, iPad and Apple Watch. It has no accounts, no ads, no analytics, and no developer-operated server; training data stays on the device and a complete JSON export/import is available. The application is released under GPLv3-or-later with the Cladiron App Store Exception; brand assets remain protected under TRADEMARKS.md. Exercise data/images from free-exercise-db (CC0) and Wikimedia assets (CC BY-SA) are attributed in Settings → About.

The tracker is free: logging, history, PRs, analytics, assessments, routines, Apple Health import/write, and JSON export/import.

All features, including coach planning and Watch execution, work without purchase. The optional $29.99
contribution is one-time, unlocks nothing, and only adds the Supporter badge on
Home after a successful Apple transaction.

HealthKit is used to read steps, heart rate, and workouts recorded by Apple Watch or other apps, and to save summary workouts back to Apple Health. Detailed set/reps/weight history is stored only on the device because HealthKit has no structured schema for it; it is never mirrored to iCloud.

Bluetooth is used only for standard heart-rate monitors (iPhone and Apple Watch) and bike speed, cadence and power sensors (iPhone). The rest timer stays in-app with haptic feedback and does not schedule system alarms. Location is used once while the app is open to check local weather through Apple WeatherKit; the Apple Weather mark and data-source link are beside the weather at the top of Today. For outdoor workouts it starts during the Get Ready countdown and continues in the background only until that workout ends. The audio background mode is used only for short spoken/tone workout cues and timers during an active workout; the app does not play continuous audio.

This version includes a companion Apple Watch app for phone-free workouts (strength, HIIT/boxing, and cardio including swim). The watch app runs an HKWorkoutSession for live heart rate, saves workouts to Apple Health, and relays completed sessions to the iPhone over WatchConnectivity. Like the phone app, it has no accounts and no developer server.

This build has no iCloud entitlement and never opens a CloudKit store. Health-bearing workout history stays on the device. The developer operates no server and cannot access the data, so App Privacy remains "Data Not Collected". A complete JSON export/import is the backup and device-migration path.

Restrict Equipment is a local-only preference. It requests no additional permission, account, or network access; selections are stored in UserDefaults and included only in the user-initiated JSON export/import. Exercise names, equipment labels, and step-by-step instructions are bundled with the app from the open free-exercise-db-plusplus dataset and use locale → base language → English fallback. No translation service or network request is used at runtime.

Coach says is also local-only and enabled by default. It uses Apple’s on-device Foundation Models and has no network implementation for prompts or results. On the live strength screen the app computes a deterministic insight in Swift and always shows it; the model may only reword that line, and rewording that invents a number is rejected. Other Coach says surfaces use the model with a twelve-second timeout and show the coach as currently unavailable if it cannot answer, instead of canned or preloaded copy. Users can disable it in Settings, and the app does not calculate messages while it is off. The Supporter badge is shown only after a verified contribution and can be hidden independently without changing Supporter status.
```

## Privacy Answers

App Privacy posture:

```text
Data Not Collected
```

Rationale:

- No account or profile is created on a developer server.
- No analytics, telemetry, advertising SDK, crash reporter, or third-party SDK is
  present.
- Health, Bluetooth, and Location data stay on device; only the WeatherKit forecast lookup shares the current location with Apple.
- Training data stays on the user's device; the developer operates no server
  and cannot access it. Export/import is user-initiated.
- In-app purchases are processed by Apple; the app only stores local supporter
  state in UserDefaults.
- Restrict Equipment selections are stored in UserDefaults on device and are
  included only in the user-initiated JSON export/import.
- Coach says prompts and results stay on device with Apple Foundation Models;
  no prompt, result, or derived health information is sent to the developer or
  an external provider.
- User data can be exported/imported locally through the app.

## Manual Link Checklist

- Marketing URL: `https://www.parso.guru`
- Support URL: `https://github.com/johnarleyburns/parso-workout-ios-app/issues`
- Privacy Policy URL: `https://johnarleyburns.github.io/parso-workout-ios-app/privacy.html` (published from
  this repo's `gh-pages` branch; migrated off `parso.guru/cladiron_privacy`)
- Source URL: `https://github.com/johnarleyburns/parso-workout-ios-app`
- Apple App Review Guidelines: `https://developer.apple.com/app-store/review/guidelines/`
- Apple screenshot specifications: `https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/`
- Apple app privacy setup: `https://developer.apple.com/help/app-store-connect/manage-app-privacy/`

## Localized listing sources

The store JSON is the machine-readable source used by the App Store listing
workflow:

- English (U.S.): `marketing/en-US.json`
- German (Germany): `marketing/de-DE.json`
- Simplified Chinese: `marketing/zh-Hans.json`

Marketing sites:

- English: https://johnarleyburns.github.io/parso-workout-ios-app/
- German: https://johnarleyburns.github.io/parso-workout-ios-app/de/
- Simplified Chinese: https://johnarleyburns.github.io/parso-workout-ios-app/zh-hans/
- Screenshots: https://johnarleyburns.github.io/parso-workout-ios-app/#screens
- Source: https://github.com/johnarleyburns/parso-workout-ios-app

The published screenshot matrix is 5 dark + 5 light iPhone screens, 5 dark +
5 light iPad screens, and one dark Apple Watch cardio screen for each locale
(watchOS has no light appearance; the Watch simulator capture job is currently
unreliable, so the existing cardio capture is retained). The website and App
Store set are generated from the same current build by
`scripts/generate-ipad-screenshots.sh`, `scripts/generate-watch-screenshots.sh`,
and `scripts/publish-screenshots.py`.
