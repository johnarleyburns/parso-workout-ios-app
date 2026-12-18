# Watch field-test requirements — Strength, Set entry, Cardio, Yoga — 2026-12-18

Source: tester feedback after exercising the Watch and phone after the 2026-12-17 field-test fixes.
Status legend: `[ ]` not done · `[x]` implemented and audited against this file.

## Watch — Home, Strength, Routines, Review

- [x] **H1 — Routines is a top-level Watch face, not a Home list item.** Remove
  "Routines" from the Watch Today/Home item list. Add a top-level "Routines" face
  reachable by scrolling right at the top level from Today. Order it after
  muscle groups and before history (`Today`, `This Week`, `Muscles`, `Routines`,
  `Workouts`/History).
- [x] **S1 — My Routines is first in Strength.** Watch > Strength must show
  "My Routines" FIRST in the list, not last.
- [x] **S2 — Routine review has a duplicate Start at the top.** Watch > Strength >
  pick routine > Review must show a Start button at the top so the user can start
  immediately without scrolling to the bottom (keep the existing bottom start
  action as well).
- [x] **S3 — Routines can start after selection.** Watch > Routines must let the
  user start a routine after selecting it.
- [x] **S4 — Review exercise rows move Sets under the muscle row.** Watch >
  Strength > Review exercise items currently show image, exercise name, muscle,
  and sets, with sets in its own trailing column. Remove the sets column. Put the
  set count on its own row beneath the muscle group so the row has more width.
- [x] **S5 — Exercise detail shows muscles graphically.** Watch > exercise detail
  must render the muscle groups graphically (muscle map/diagram), not only list
  their names.

## Watch — Set entry, Rest, Active workout faces

- [ ] **E1 — Set entry fits entirely in the watch face; no scrolling.** All set
  entry content and controls must be visible within the watch face without
  scrolling.
- [ ] **R1 — Rest fits entirely in the watch face; no scrolling.** All rest
  content and controls must be visible within the watch face without scrolling.
- [ ] **E2 — Set counter in top-left toolbar.** Watch > set entry must show
  "Set n/m" in the top-left toolbar, not on its own separate row.
- [ ] **E3 — Smaller exercise name font.** The exercise name on set entry is too
  large and must use a smaller font.
- [ ] **E4 — Ellipsis on the far right of the exercise name row.** Watch > set
  entry must place the "..." ("more") button at the far right on the same row as
  the exercise name.
- [ ] **E5 — Last-time row shares the RPE row.** Move the "last <weight>x<reps>"
  text to the row below the exercise name, in smaller text, on the same row as
  RPE; RPE sits at the far right.
- [ ] **E6 — Correct RIR/RPE behavior in the set-entry ellipsis menu.** Watch >
  set entry > "..." must let the user switch between RIR (reps in reserve) and
  RPE (rate of perceived exertion), with the meanings wired correctly (they are
  currently mixed up).
- [ ] **E7 — Direct numeric entry popup for weight and reps.** Double-tapping
  the weight or reps field opens a full-watch-face, non-scrollable numeric keypad
  popup to enter that value directly.
- [ ] **R2 — Rest title in top-left toolbar.** Watch > Rest must show the
  exercise name in the top-left toolbar, not in a row below the toolbar.
- [ ] **A1 — "Exercises" is in top-left toolbar.** Watch > active workout >
  Exercises must place "Exercises" in the top-left toolbar, not on a separate row.
- [ ] **A2 — "Heart rate" is in top-left toolbar with no extra top space.**
  Watch > active workout > Heart rate must place "Heart rate" in the top-left
  toolbar, not on its own row; remove extra space above the heart-rate content.
- [ ] **A3 — "Controls" is in top-left toolbar.** Watch > active workout >
  Controls must place "Controls" in the top-left toolbar, not on a separate row.
- [ ] **A4 — Audit all Watch titles for toolbar placement.** Mature active-workout
  and other Watch faces must not put the title in its own row when the design
  calls for the top-left toolbar; fix any remaining separate title rows.
- [ ] **A5 — Partners reorder works in active workout.** Watch > active workout >
  Partners currently only says "next" and does not let the user reorder partners.
  It must let the user change the partner order.

## Watch — Cardio

- [ ] **C1 — Run Steady state / Intervals fit without scrolling.** Watch > Run:
  both "Steady state" and "Intervals" setup screens must fit the full watch
  screen with no scrolling.
- [ ] **C2 — Boxing "Work" fits.** Watch > Boxing: the "Work" label does not
  fit; slightly reduce left/right margins of the text and buttons so everything
  fits.
- [ ] **C3 — Long cardio titles ticker instead of overwriting the clock.** Watch >
  any cardio: the activity name (for example an interval name) sometimes runs
  into the clock on the right. It must not overwrite the clock; when too long it
  scrolls/marquees ("tickertape").
- [ ] **C4 — Intervals has a floating bottom-right ">>" skip button.** Watch >
  any cardio > Intervals: add a bottom-right floating ">>" toolbar button to skip
  to the next rest/work item.
- [ ] **C5 — Active cardio summary shows elapsed and remaining.** Watch > any
  cardio > active workout summary: for any defined-time workout (including
  intervals), show elapsed time far left and remaining time far right on the same
  row.

## Watch and Phone — Yoga and Hot 26

- [ ] **Y1 — Hot 26 Single variant (Watch and Phone).** Add a "Hot 26 Single"
  routine doing each pose only once, with the adjusted total time calculated.
- [ ] **Y2 — Hot 26 Fast variant (Watch and Phone).** Add a "Hot 26 Fast" routine
  doing each pose only once and for HALF the time per pose, with the adjusted
  total time calculated.
- [ ] **Y3 — Watch yoga poses hide file URLs/info.** Watch > Yoga > Poses must not
  show file URLs/file info on Watch (not enough room); show that information on
  the phone instead.
- [ ] **Y4 — Yoga routine detail has a second Start at the top.** Watch > Yoga >
  routine must add a duplicate start button at the very top so the user can
  easily start the routine/exercise.
- [ ] **Y5 — Active yoga has bottom-right ">>" advance control.** Watch > Yoga >
  active workout: add a floating ">>" toolbar button at the bottom far right to
  advance to the next pose. Remove "tap to pause" behavior; pausing/resuming is
  done by scrolling left to the pause/resume summary face.
- [ ] **Y6 — Active yoga has bottom-left "<info>" asana button.** Add an info
  button at the bottom left to show the description of the current asana.
- [ ] **Y7 — Active yoga shows Sanskrit name under English and smaller timer.**
  Show the Sanskrit name in smaller text below the English name, and make the
  large "remaining time" at the bottom a smaller font to leave more room.
- [ ] **Y8 — Yoga routine and pose images scale consistently.** Watch > Yoga >
  routines: routine rows have varying image aspect ratios/heights. Scale the
  image width to be constant for the allowed space and vary only the image/row
  height to be just tall enough for the image plus margin. Do the same image
  scaling for Watch > Yoga > Poses.

## Acceptance / audit paths

1. Watch Today: no Routines row; swipe right through top-level pages
   `Today → This Week → Muscles → Routines → Workouts`; Routines is reachable and
   its routines can be selected and started.
2. Watch Strength: My Routines is first; choose routine > Review: top Start
   works without scrolling, bottom Start still works; exercise row has no sets
   column and shows sets beneath muscle; info opens detail with graphical muscle
   groups.
3. Watch active strength set entry: no scroll; `Set n/m` top-left; smaller
   exercise name with `...` far right; last-time + RPE share the next row with RPE
   far right; `...` switches RIR/RPE correctly; double-tap weight/reps opens a
   non-scrollable full-screen number pad.
4. Watch Rest: no scroll; exercise name in top-left toolbar.
5. Watch active workout Exercises / Heart rate / Controls: titles in top-left
   toolbar, no separate title rows, no extra space above heart rate; Partners can
   reorder partners.
6. Watch Run / all cardio: Steady state and Intervals fit without scrolling;
   Boxing Work fits; long cardio titles ticker without hitting the clock;
   Intervals has bottom-right `>>` skip; defined-time active summary shows elapsed
   left and remaining right on one row.
7. Watch and Phone Yoga: Hot 26 Single and Fast appear with correct recalculated
   totals; Watch pose pages show no file URL/info (phone shows it); Yoga routine
   detail has top Start; routine and pose images scale with constant allowed width
   and fitted variable height; active yoga has bottom-right `>>`, bottom-left
   info, no tap-to-pause, Sanskrit below English, smaller remaining timer.
