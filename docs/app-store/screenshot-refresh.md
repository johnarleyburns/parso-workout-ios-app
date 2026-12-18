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
  logging, Programs, Restrict Equipment, Settings/Support, Find, plus
  `{light,dark}/full/<SwiftUIViewName>.png` for every user-facing iPhone screen
  in `PhoneScreenshotCatalog.swift`.
- `cadence-ipad-screenshots` — the same screens in light and dark at iPad
  regular width, plus the same `{light,dark}/full/<SwiftUIViewName>.png`
  catalogue at iPad size.
- `cadence-watch-screenshots` — Today, set logging, the real rest timer,
  exercise how-to, HIIT and cardio. Watch workout UI is dark-first; the
  phone/iPad sets carry the light theme matrix. It also contains
  `{light,dark}/full/<SwiftUIViewName>.png` for every user-facing Watch screen
  in `WatchScreenshotCatalog.swift`.

The workflow has a `target` input (`all`, `iphone`, `ipad`, `watch`) and an
`appearance` input (`both`, `dark`, `light`) so one device and theme can be
recaptured without touching the rest of the matrix. Watch `rest` starts a Quick
Lift and logs its first set in Debug so the capture is the production rest
screen, not a mock.

## Publish

Download the artifacts and copy them into the repository with:

```sh
gh run download <run-id> -D /tmp/cadence-screenshots
python3 scripts/publish-screenshots.py --input /tmp/cadence-screenshots
```

Add `--language de` or `--language zh-Hans` to write the localized set to
`docs/assets/<slug>/...` and `docs/app-store/screenshots/<slug>/...`. The
English set stays at the existing root paths. Narrow a refresh with
`--family iphone|ipad|watch`, `--appearance light|dark`, or
`--keys home,workout` (Watch keys include `rest`). For example, the last
narrow refresh was:

```sh
python3 scripts/publish-screenshots.py --input /tmp/cadence-screenshots \
  --family iphone --appearance dark --language en
python3 scripts/publish-screenshots.py --input /tmp/cadence-screenshots \
  --family watch --appearance dark --language en --keys rest
```

That writes:

- `docs/assets/{light,dark}/` at 900×1947 WebP for the website, plus
  `docs/assets/ipad/{light,dark}/` at 1200×1600.
- `docs/assets/watch/{light,dark}/` for the Watch strip, plus
  `docs/assets/watch/{light,dark}/full/` for **The full watch interface**.
- `docs/assets/{light,dark}/full/` for **The full phone interface** and
  `docs/assets/ipad/{light,dark}/full/` for **The full iPad interface**.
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

`-CadenceScreenshotCatalog` walks every case in `PhoneScreenshotCatalog.swift`
in one launch on iPhone or iPad. The app seeds deterministic catalog fixtures
(history, templates, assessments, scheduled workouts, custom routines and
catalog poses) and writes `PREPARING:<ViewName>` / `READY:<ViewName>` to a
Documents state file, waiting for the capture script's `ACK:<ViewName>` so each
frame is captured only after the real SwiftUI view mounts. Production launches
ignore the hook.

`-CadenceWatchScreenshotSeed` seeds Watch-local history.
`-CadenceWatchScreenshotStrength` opens a Quick Lift set card and
`-CadenceWatchScreenshotCardio` opens Quick Cardio with deterministic demo
metrics. `-CadenceWatchScreenshotCatalog` walks every case in
`WatchScreenshotCatalog.swift` in one launch; the app writes
`PREPARING:<ViewName>` / `READY:<ViewName>` to a Documents state file and waits
for the capture script's `ACK:<ViewName>`, so each frame is captured only after
the real SwiftUI view mounts. Production launches ignore every hook.
