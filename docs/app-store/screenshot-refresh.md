# Screenshot refresh gate

The checked-in screenshots are the current App Store / website source set. They
are generated from the shipped build, never hand-assembled in a design tool.
Every screenshot uses seeded non-identifying data and contains no debug
identifiers.

## Capture matrix

The **App Screenshots** GitHub workflow runs
`scripts/generate-ipad-screenshots.sh --device iphone|ipad` and
`scripts/generate-watch-screenshots.sh`, then uploads:

- `cadence-iphone-screenshots` — light and dark: Home, Progress, Coach,
  Strength logging, Programs, Restrict Equipment, Settings/Support, Find.
- `cadence-ipad-screenshots` — the same screens in light and dark at iPad
  regular width.
- `cadence-watch-screenshots` — light and dark: Watch Home, set entry, and
  Quick Cardio.

The workflow has a `target` input (`all`, `iphone`, `ipad`, `watch`) so a single
device can be recaptured without rebuilding the other two.

## Publish

Download the artifacts and copy them into the repository with:

```sh
gh run download <run-id> -D /tmp/cadence-screenshots
python3 scripts/publish-screenshots.py --input /tmp/cadence-screenshots
```

That writes:

- `docs/assets/{light,dark}/` at 900×1947 WebP for the website.
- `docs/assets/watch/{light,dark}/` for the Watch strip.
- `docs/app-store/screenshots/{iphone,ipad,watch}/{light,dark}/` at native
  simulator resolution for App Store Connect.

The website defaults to the dark captures and includes a Dark / Light control;
the light set is part of the published matrix, not a one-off.

## Debug-only capture hooks

`-CadenceScreenshotSeed` seeds deterministic strength/cardio history.
`-CadenceScreenshotSettings`, `-CadenceScreenshotEquipment`,
`-CadenceScreenshotProgress`, `-CadenceScreenshotFind`,
`-CadenceScreenshotPrograms`, `-CadenceScreenshotCoach`, and
`-CadenceScreenshotWorkout` open the corresponding phone surface. The live
workout route is captured last because an active session persists across app
relaunches.

`-CadenceWatchScreenshotSeed` seeds Watch-local history.
`-CadenceWatchScreenshotStrength` opens a Quick Lift set card and
`-CadenceWatchScreenshotCardio` opens Quick Cardio with deterministic demo
metrics. Production launches ignore every hook.
