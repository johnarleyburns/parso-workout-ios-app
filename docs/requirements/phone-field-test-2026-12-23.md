# Phone field-test requirements — 2026-12-23

Source: tester feedback after exercising the phone and Apple Watch on the
2026-12-23 field build. Status legend: `[ ]` not done · `[x]` implemented and
audited against this file.

## Phone — Today

- [x] **TD1 — Easy options includes easy yoga; remove Choose any workout.**
  Phone > Today > Easy options must offer an easy yoga option and must not show
  "Choose any workout" at the bottom.
- [x] **TD2 — Today title is a local-time greeting.**
  Phone > Today: replace the "Today" title with the local-time-appropriate
  greeting: Good morning / Good day / Good afternoon / Good evening / Good night.
- [x] **TD3 — Remove Coach Says everywhere.**
  Eliminate the Coach Says feature from the UI, Settings, backend/engine, and
  tests. Update README to state that the LLM Coach Says feature was removed
  because of poor quality responses from the on-device LLM due to its extremely
  small model size and context window.
- [x] **TD4 — Two-by-two launcher with Easy tile; remove Easy options header link.**
  Phone > Today > remove "Easy options" from the Start header and instead add an
  "Easy" button tile like Strength/Cardio/Yoga. Layout is 2 x 2: Strength and
  Cardio on the first row, Yoga and Easy on the second row. Increase tile size
  so the buttons consume the layout.
- [x] **TD5 — Recommended strength goes straight to Workout Plan.**
  Phone > Today: tapping a strength workout in the Recommended section must open
  the Workout Plan page directly. The intermediate preview page showing the
  schedule, warm-up/cooldown and exercise list must not exist/appear for this.

## Phone — Workout Plan, Edit, Swap, Add Exercise and Summary

- [x] **WP1 — Workout Plan exercise rows: no image, no per-row overflow; expansion actions.**
  Phone > Workout Plan: remove the small image at the left of each exercise row
  and remove the "..." overflow menu on each exercise item. When an exercise row
  is expanded, show a bottom row of two buttons whose first button is "Details"
  to show exercise details.
- [x] **WP2 — Exercise Details bottom Swap.**
  If the Workout Plan exercise "Details" screen is opened, its bottom must show
  a single button "Swap" that opens the swap screen, or the user can dismiss to
  return to Workout Plan.
- [x] **WP3 — Swap flow confirms via detail screen, never swaps on tap.**
  When "Swap" opens the swap screen, exercise rows must not show an exercise
  image. Tapping an exercise in the Swap screen must NOT swap immediately;
  instead it opens the exercise detail screen with a single bottom "Swap"
  button. Pressing Swap closes and returns to the Workout Plan; dismissing the
  detail returns to the Swap screen with the suggested exercise list.
- [x] **WP4 — Swap > Search all rows and detail confirmation.**
  Phone > Swap > Search all must not show exercise images or the info icon on
  each row. Opening/expanding an exercise provides a "Details" action to see
  the exercise details; the details screen has a single bottom "Swap" button
  that returns to Workout Plan, or the user can dismiss back to the Swap
  Exercise screen.
- [x] **WP5 — Remove Schedule this workout from Workout Plan.**
  Phone > Workout Plan: remove the "Schedule this workout" checkbox from the
  bottom. Scheduling is only done directly from the Calendar tab.
- [x] **WP6 — Workout Plan Volume Summary simplification.**
  Phone > Workout Plan > Volume Summary: remove the Trained/Planned selector
  and the "this workout / planned" set detail. It should just say
  "Planned <m> exercises totalling <n> sets".
- [x] **WP7 — Workout Plan delete and toolbar/menu changes.**
  Phone > Workout Plan: allow sliding an exercise row to delete it. Remove the
  "+" upper-right toolbar icon and add an "Add Exercise" menu item to the
  overflow menu instead.

## Phone — Strength active workout, set entry, rest and warm-up

- [x] **SE1 — Warm Up visual redesign.**
  Phone > Warm Up must use the same color scheme as other app screens
  (white/green on black in dark mode), with "Warm Up" text, the countdown, and
  the Skip button following the color scheme. Remove the "+1 min" and pause
  buttons.
- [x] **SE2 — Set entry header alignment.**
  Phone > set entry: place "Show details" on the same row as "Set m of n" and
  the exercise primary muscle (for example "Set 1 of 3" and "Glutes"), to the
  right of the muscle, at the same font size as "Set m of n" / muscle.
- [x] **SE3 — Overflow "Exercise List" terminology.**
  Phone > set entry overflow menu: rename "Routine details" to "Exercise List".
- [x] **SE4 — Overflow Rep Scheme item.**
  Phone > set entry: add an overflow item "Rep Scheme" for the routine's rep
  scheme or default scheme.
- [x] **SE5 — Added exercise respects rep scheme set count.**
  Phone > set entry: when adding an exercise, the exercise's or default rep
  scheme must be respected. For example, on an 8-8-8 scheme an added exercise
  must plan three sets, not five.
- [x] **SE6 — Rest Next Up row detail/swap.**
  Phone > Rest: on the "Next up" row remove the exercise image; add a chevron
  at the right side of the exercise row that opens the exercise detail screen
  for the next exercise, with "Swap" at the bottom to optionally change the
  upcoming exercise, or dismiss to return to rest.
- [x] **SE7 — Rest no-more-exercises Add Exercise.**
  Phone > Rest: when Next Up has no more planned exercises, below the text
  "No more exercises planned" show a button "Add Exercise" that opens the Add
  Exercise screen so the user can continue working out.
- [x] **SE8 — Add Exercise opens immediately.**
  Phone > Add Exercise must appear immediately (or with only a very brief
  spinner). Opening Add Exercise from the overflow menu must not show a blank
  screen for ~15 seconds before the list appears.
- [x] **SE9 — Add Exercise rows and details.**
  Phone > Add Exercise: do not show exercise images on this screen and remove
  the "+" button on each exercise row. Show a ">" chevron; tapping it opens the
  exercise detail screen for that exercise. From detail, the user can dismiss
  back to Add Exercise or tap the bottom "Add Exercise" button to add the
  exercise and return to the workout.
- [x] **SE10 — Add Exercise Best Fit says Details.**
  Phone > Add Exercise: the top "Best Fit" row/button currently labeled "Add"
  must say "Details", opening exercise details; the detail screen's bottom
  "Add Exercise" button returns to the workout, or dismissing returns to Add
  Exercise.
- [x] **SE11 — Strength summary Edit only on Exercises screen.**
  Phone > summary for strength workouts: remove "Edit" from the workout
  top-right toolbar. Edit must only appear on the Exercises summary screen so
  sets can be changed there.
- [x] **SE12 — Exercise summary rows and editing.**
  Phone > summary > Exercises: remove the image from each exercise row, show
  full set details in small text next to sets (weight and reps for each set),
  and provide an Edit button to change sets/reps/weight and slide-to-delete the
  exercise.

## Phone — Heart Rate connectivity and Connect Heart Rate UI

- [x] **HR1 — Strength Apple Watch HR connection.**
  Phone > strength active workout: Apple Watch HR used to connect. When the
  Watch says "Recording pulse" and shows BPM, the phone's Connect Heart Rate
  screen is stuck at "Reconnecting". Fix the Watch-to-phone HR connection for
  strength so live HR arrives and the connection state resolves.
- [x] **HR2 — Cardio Apple Watch HR arrival regression.**
  Phone > cardio: Apple Watch HR is not arriving on the phone even though the
  Cladiron app on the phone shows BPM. This recently regressed after months of
  working; restore Watch-to-phone HR delivery for cardio.
- [x] **HR3 — Strength "No heart rate?" prompt.**
  Phone > Strength > Connect Heart Rate: show the "No heart rate?" question
  just like Cardio does.
- [x] **HR4 — Connect Heart Rate details hidden by default.**
  Phone > Connect Heart Rate: move the texts "Cladiron opens on your Apple
  Watch", "You can also start an exercise...", and "No heart rate arrived..."
  below the "Use a Bluetooth chest strap..." text, all at the same font size,
  and hide all of this text by default under a small "Show details..." control
  below "Connect Heart Rate" so the user can hide/show the details (hidden by
  default).

## Phone — Cardio setup, intervals and active cardio

- [x] **CA1 — Cardio setup left alignment.**
  Phone > Cardio: the "Up Next" / "Rowing" / "Start" text and buttons must be
  left-aligned with Cardio, Activity, and Steady/Intervals as expected.
- [x] **CA2 — Interval selection rows and Change button.**
  Phone > Intervals: remove the checkmark from each row and remove the "Change"
  button from the bottom of the Intervals screen. Instead the user selects by
  clicking the interval itself, with the Change button available to select it.
- [x] **CA3 — Cardio setup declutter and bottom Start.**
  Phone > Cardio: remove the warm-up / cool-down / goal / activity / heart-rate
  / goal sections from the main setup surface and put them in the overflow
  settings menu. Move Start to the bottom of the screen instead of inside the
  "Up Next" section. Start must not have its own section background/border; it
  should sit directly on the screen.
- [x] **CA4 — Active intervals Skip Phase without confirmation.**
  Phone > Cardio > active interval workout: tapping "Skip phase" in the
  overflow must skip immediately without a confirmation dialog.
- [x] **CA5 — Active intervals Cool-Down next label.**
  Phone > Cardio > active interval workout: when "Next" shows Cool-Down, show
  just "Cool Down" and not the cool-down time, which overflows the text area.

## Apple Watch — follow-up after Watch field testing

- [x] **W1 — Strength exercise list rows have no images.**
  Watch > Strength > Workout: remove the exercise image next to each exercise
  in the exercise list; rows are text and progress only.
- [x] **W2 — Exercise list is not a slidable top-level Watch page.**
  Watch > Strength: remove the exercise list from the horizontal top-level
  strength pager. It stays reachable from the active-workout Summary / Sets
  link (and after finishing the workout from summary/history).
- [x] **W3 — Exercise list Add exercise is text only.**
  Watch > Strength > Exercise List: remove the `+` icon from Add exercise and
  show just the text label.
- [x] **W4 — Set entry Details/More rows have no icons.**
  Watch > Strength > Set Entry: remove the info icon from Details and the
  ellipsis icon from More; show only the text for each row.
- [x] **W5 — Rest screen single floating green checkmark, no time controls.**
  Watch > Strength > Rest: remove +30s and Skip buttons and replace them with
  one floating green checkmark button at bottom center that skips/advances to
  the next set.
- [x] **W6 — Rest screen removes weight/reps clutter and simplifies edit.**
  Watch > Strength > Rest: remove the weight and reps fields/readouts from
  rest; replace "Edit Set ›" with one full-width text button "Edit Last Set".
- [x] **W7 — Set entry RPE/RIR match field height.**
  Watch > Strength > Set Entry: make the RPE and RIR buttons the same height
  as the weight/reps fields.
- [x] **W8 — Digital Crown adjusts weight or reps instead of scrolling.**
  Watch > Strength > Set Entry: turning the Digital Crown changes the focused
  weight or reps value instead of scrolling the page.
- [x] **W9 — Remove the Find exercise Watch face.**
  Watch > Strength: remove the Find Exercise top-level pager face. Find is
  reachable only from Exercise List > Add Exercise.
- [x] **W10 — Partners screen has only one Done action that dismisses cleanly.**
  Watch > Strength > Summary > Partners: while editing partners there must not
  be Dismiss, Reorder, or Done reordering buttons; show only one Done button
  and remove all partner-editing controls after leaving the partners face.
- [x] **W11 — Strength summary cardio minutes cannot inherit a previous workout.**
  Watch > Strength > Summary after a workout: cardio-time/attribution minutes
  must be scoped to the just-finished workout (never show a multi-hundred-minute
  light attribution inherited from an automatically ended previous workout).
- [x] **W12 — Cardio Dismiss sits at the bottom of the content window.**
  Watch > Run (and every other cardio setup, including Run > Intervals): do not
  show a floating Dismiss button; place the Dismiss button at the bottom of the
  scroll content window.
- [x] **W13 — Interval rows remove Info and select via detail.**
  Watch > Intervals: remove the per-row info button entirely. Selecting an
  interval opens its full details, with a bottom Select/Change action that
  chooses that interval; back/dismiss returns to the list.
- [x] **W14 — Interval and all-cardio summaries show Max HR and attribution.**
  Watch > Cardio > Summary after workout: show Max HR and cardio attribution
  (Light / Moderate / Vigorous / cardio credit) for every cardio workout,
  including steady cardio, run, swim and intervals/boxing.
- [x] **W15 — Interval warm-up face has no controls.**
  Watch > Intervals > Warm Up: remove Pause, Skip and +1 buttons from this
  face; those controls remain reachable on the adjacent controls/summary page.

## Apple Watch — second follow-up (added 2026-12-23)

- [x] **W16 — Dismiss is never floating on any Watch screen.**
  Watch: the Dismiss button must never be a floating/safe-area footer on any
  screen; it must always sit at the bottom of the scrollable content.
- [x] **W17 — Yoga active pose vertical spacing.**
  Watch > Yoga > active pose: reduce the margin between the top of the pose
  image and the bottom of the top toolbar, and reduce the margin between the
  bottom of the pose image and the top of the pose timer.
- [x] **W18 — Yoga summary face has four equal buttons only.**
  Watch > Yoga > active practice summary face (far-left swipe): show four
  equal buttons only — Pause/Resume, End practice, Skip pose, List poses —
  with nothing else.
- [x] **W19 — Yoga pose name always tickers and baseline-aligns with the clock.**
  Watch > Yoga > active pose: the pose name must always scroll as a tickertape
  even when short; the bottom of the pose-name text must baseline-align with
  the bottom of the upper-right clock time.
- [x] **W20 — No Dismiss where Done already exists.**
  Watch > Yoga post-workout summary: remove Dismiss because Done exists; audit
  and remove Dismiss wherever Done already exists on all Watch faces.
