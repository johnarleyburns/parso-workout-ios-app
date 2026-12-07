# Screenshot refresh gate

The checked-in screenshots are the current App Store / website source set. They
are generated from the shipped build, never hand-assembled in a design tool.
Every screenshot uses seeded non-identifying data and contains no debug
identifiers.

## Capture matrix

The **App Screenshots** GitHub workflow runs
`scripts/generate-ipad-screenshots.sh --device iphone|ipad --language en|de|zh-Hans`.
The iPhone job also runs `scripts/generate-watch-screenshots.sh --language en|de|zh-Hans`
against the watch app embedded in that build. It uploads:

- `cadence-iphone-screenshots` — light and dark: Home, Progress, Strength
  logging, Programs, Restrict Equipment, Settings/Support, Find.
- `cadence-ipad-screenshots` — the same screens in light and dark at iPad
  regular width.
- `cadence-watch-screenshots` — Watch Quick Cardio with live BPM, zone, and
  laps. Watch workout UI is dark-first; the phone/iPad sets carry the light
  theme matrix.

The workflow has a `target` input (`all`, `iphone`, `ipad`, `watch`) so the
iPhone (including Watch), iPad, or Watch set can be recaptured independently.

## Publish

Download the artifacts and copy them into the repository with:

```sh
gh run download <run-id> -D /tmp/cadence-screenshots
python3 scripts/publish-screenshots.py --input /tmp/cadence-screenshots
```

Add `--language de` or `--language zh-Hans` to write the localized set to
`docs/assets/<slug>/...` and `docs/app-store/screenshots/<slug>/...`. The English set stays at the existing root
paths. That writes:

- `docs/assets/{light,dark}/` at 900×1947 WebP for the website, plus
  `docs/assets/ipad/{light,dark}/` at 1200×1600.
- `docs/assets/watch/{light,dark}/` for the Watch strip.
- `docs/app-store/screenshots/{iphone,ipad,watch}/{light,dark}/` at native
  simulator resolution for App Store Connect.

The website defaults to the dark captures and includes a Dark / Light control;
the light set is part of the published matrix, not a one-off.

## Debug-only capture hooks

`-CadenceScreenshotSeed` seeds deterministic strength/cardio history.
`-CadenceScreenshotSettings`, `-CadenceScreenshotEquipment`,
`-CadenceScreenshotProgress`, `-CadenceScreenshotFind`,
`-CadenceScreenshotPrograms`, and `-CadenceScreenshotWorkout` open the
corresponding phone surface. Progress captures also pass
`-CadenceScreenshotNoCoachSays` so the simulator-only "Coach unavailable"
placeholder never reaches marketing. The live
workout route is captured last because an active session persists across app
relaunches.

`-CadenceWatchScreenshotSeed` seeds Watch-local history.
`-CadenceWatchScreenshotStrength` opens a Quick Lift set card and
`-CadenceWatchScreenshotCardio` opens Quick Cardio with deterministic demo
metrics. The watchOS simulator runtime is not always bootable on hosted CI, so
the watch-only job is best-effort; the iPhone job also attempts the same capture
from its embedded watch build. Production launches ignore every hook.
