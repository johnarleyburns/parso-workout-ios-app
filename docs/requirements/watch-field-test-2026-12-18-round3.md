# Watch field-test requirements — round 3 — 2026-12-18

Source: tester feedback after exercising the Watch and phone after the
2026-12-18 follow-up batch. This round supersedes earlier C4 (floating interval
skip) and Y5/Y6 (floating yoga info/next) controls.

Status legend: `[ ]` not done · `[x]` implemented and audited against this file.

## Watch — Cardio setup and saved summaries

- [x] **R3-1 — Run > Intervals hides the Warm-up card.** Watch > Run > Intervals:
  after choosing an interval protocol, the review screen must not show a
  separate "Warm-up" row; every interval protocol already carries its built-in
  warm-up phase.
- [x] **R3-2 — Cardio saved title lives in the top-left toolbar.** Watch > Run
  (and every cardio type, including intervals): "Run saved" / "Walk saved" /
  "Intervals saved" / etc. must sit in the top-left toolbar row (tickertaping
  when long), not as a separate line beneath the toolbar.
- [x] **R3-12 — Zone bar values are raw whole minutes.** Watch > cardio saved >
  Time in zones: the value beside each zone bar is raw whole minutes with no
  `min` suffix, colon, or seconds, so it stays inside the Watch face.

## Watch — Warm-up and interval faces

- [x] **R3-3 — Warm-up top margin reduced.** Watch > Warm-up: remove the large
  top gap above the large timer text so the timer, heart rate, progress, timing
  rows and bottom controls sit higher and fit the face.
- [x] **R3-4 — Intervals work/rest has no floating ">>" button.** Watch >
  Intervals > Work/Rest: remove the floating top-right `>>` skip button; skip
  remains available on the Controls page.
- [x] **R3-5 — Intervals work/rest top margin reduced.** Watch > Intervals >
  Work/Rest: remove the excess top gap above the "Work · Round n/m" /
  "Rest · Round n/m" text and let the headline use the full width now that the
  floating button is gone.

## Watch and phone — Yoga / Hot 26

- [x] **R3-6 — Distinct authentic Hot 26 photos.** Watch and phone "Hot 26",
  "Hot 26 Single", and "Hot 26 Fast" must each have a different authentic Hot 26
  photo, bundled on both surfaces.
- [x] **R3-7 — Active yoga pose name tickertapes.** Watch > Yoga > active pose:
  the pose name in the top-left toolbar must scroll as a tickertape when it is
  wider than the available toolbar space so the full name is readable.
- [x] **R3-8 — Active yoga photo top margin reduced.** Watch > Yoga > active
  pose: remove the excess space above the pose photo.
- [x] **R3-9 — Active yoga timer is smaller.** Watch > Yoga > active pose: reduce
  the remaining-time font below the previous minimum.
- [x] **R3-10 — Active yoga removes info and ">>" buttons.** Watch > Yoga >
  active pose: remove the floating info and `>>` buttons and place the remaining
  pose instructions, breath, cues, modifications and avoid-if text at the bottom
  of the page so the user can scroll through it.

## Watch — Toolbar title audit

- [x] **R3-11 — Every long top toolbar title tickertapes.** Audit all Watch
  screen titles and make the shared status-row title automatically scroll when
  text overflows instead of truncating; long pose, exercise, routine, interval,
  and cardio names all use the same clipped ticker behavior.

## Acceptance / audit paths

1. Watch > Run > Intervals > choose a protocol: review shows the protocol and
   Start only, no Warm-up row.
2. Watch > Warm-up: timer sits near the top below the title, with controls still
   reachable at the bottom.
3. Watch > Intervals > Work/Rest: no floating `>>` button; headline sits directly
   below the toolbar; Controls page still offers Skip phase.
4. Watch > Run saved (and Walk/Cycle/Swim/Row/Boxing/Intervals/etc.): saved title
   appears in the top-left toolbar row.
5. Watch Yoga and phone Yoga libraries: Hot 26, Hot 26 Single, and Hot 26 Fast
   show three different authentic Hot 26 photos.
6. Watch > Yoga > active pose: long pose name tickers in the toolbar; photo has
   no excess top gap; timer is smaller; no floating info or `>>` controls; pose
   instructions and cues are scrollable beneath the active pose.
7. Long toolbar titles across Watch screens: any dynamic or localized title that
   overflows the left toolbar space scrolls without overwriting the clock.
8. Watch > Walk (or any cardio) > saved: "Walk saved" sits in the top-left
   toolbar row with ticker support; each Time in zones bar value is a raw whole
   minute number (for example `12`) with no unit, colon, or seconds and stays
   inside the face.
