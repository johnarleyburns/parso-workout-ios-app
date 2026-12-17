# Watch + phone field-test requirements — 2026-12-17

Source: tester feedback after exercising the Watch and iPhone UI.

## Watch

### Today / watch-face launcher
- [ ] **W1 — Strength icon is a barbell/dumbbell.** The Strength row must use the
  barbell/dumbbell glyph, never the left/right arrow glyph.
- [ ] **W2 — Remove Cardio and Intervals from the watch-face list.** The list must
  not show a generic "Cardio" row or a top-level "Intervals" row.
- [ ] **W3 — Every cardio row offers Steady state vs Intervals after tapping.**
  Tapping any cardio activity from the watch face (recent rows or All Cardio)
  opens setup with a Steady state / Intervals choice.

### Strength chooser
- [ ] **W4 — Chooser options are Routines / Coach's Pick / Previous / Empty.**
  - **Routines** opens a list of built-in and custom routines.
  - **Coach's Pick** opens the personalized suggestion flow ("suggested today").
  - **Previous** opens previous workouts as templates.
  - **Empty** starts an empty workout exactly like the old Quick Lift did.
  The old "Quick Lift" and "Suggested" labels are gone.
- [ ] **W5 — Coach's Pick uses "Strength" terminology, not "Lift".** Titles,
  loading/error copy, and review/delete copy in the Watch suggestion flow say
  Strength (the internal type names may keep Lift).

### Coach's Pick / routine review exercise list
- [ ] **W6 — Compact rows with right chevrons.** Each exercise is a row with its
  content on the left and a trailing chevron on the right; tapping the chevron
  opens the exercise info page. Remove the oversized info button that squashes
  the row content.
- [ ] **W7 — Long-press offers Delete or Swap.** Long-pressing an exercise row
  presents Delete and Swap actions. Delete removes it from this plan; Swap lets
  the user pick a replacement exercise.

### Workout set entry
- [ ] **W8 — Set counter at top center.** The `m/n` counter (e.g. `1/3`) sits at
  the top center of the watch face, not in a second row below the clock.
- [ ] **W9 — Second row is RPE (left) and Info (right).** Directly below the
  top row, RPE is on the left and the exercise-info button is on the right
  (not the exercise name).
- [ ] **W10 — Weight left, reps right, equal halves, same row.** Weight and
  reps share one row with equal width.
- [ ] **W11 — Checkmark / plus / minus actions are a pinned toolbar.** They must
  be fixed toolbar buttons and must never scroll with the set content.
- [ ] **W12 — Find Exercise jumps directly to search.** Tapping Find Exercise
  opens the search surface immediately with the text/dictation field focused.
  It must never show a separate text box-plus-button entry screen.
- [ ] **W13 — Find results chrome.** The results surface shows "Find" at the
  upper left on the top toolbar with a back arrow, followed directly by the
  search results without extra headers/spaces.

## Phone

- [ ] **P1 — Home tiles are Strength / Run / Walk / Yoga.** Replace "Cardio"
  with "Run" and replace "Intervals" with "Walk".
- [ ] **P2 — Every cardio exercise offers Steady state vs Intervals.** Every
  selectable cardio modality (including Run, Walk, Swim, Boxing, Rowing, Other,
  indoor/outdoor, and Quick Cardio picker results) must expose a Steady state
  vs Intervals choice before starting.

## Acceptance path

1. Watch Today: verify dumbbell Strength icon; no Cardio/Intervals rows; tap
   Run, Walk, Cycle, and All Cardio entries and confirm each shows Steady
   state / Intervals.
2. Watch Strength > Routines: built-in routines and custom routines appear;
   Coach's Pick opens the suggestion; Previous opens previous workouts; Empty
   opens the empty workout like the old Quick Lift.
3. Watch Strength > Coach's Pick: no "Lift" copy; exercise rows have trailing
   chevrons opening info; long-press shows Delete and Swap and both work.
4. Watch workout > set entry: `m/n` top center; RPE left / info right on the
   next row; weight left / reps right equal halves on one row; action buttons
   stay pinned; Find Exercise opens focused search directly with no Submit
   button, and results show back arrow + "Find" upper left with no extra gaps.
5. Phone Today: tiles read Strength, Run, Walk, Yoga; tapping Run/Walk and every
   cardio entry exposes Steady state vs Intervals.
