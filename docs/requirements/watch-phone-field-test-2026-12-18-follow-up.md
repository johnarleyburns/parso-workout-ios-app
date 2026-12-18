# Watch and phone field-test requirements — follow-up — 2026-12-18

Source: tester feedback after exercising the Watch and phone after the
2026-12-18 Strength/Cardio/Yoga batch.

Status legend: `[ ]` not done · `[x]` implemented and audited against this file.

## Phone — Calendar and Home

- [x] **P1 — Tapping a calendar day only highlights it.** Phone > Calendar: tapping
  any day must NOT open the "Pick a day and time for this workout" sheet/pop-up.
  It should only select/highlight that day.
- [x] **P2 — "+" shows a schedule type dropdown.** Phone > Calendar: tapping "+"
  must offer a dropdown/menu to schedule a Strength, Yoga, or Cardio workout.
- [x] **P3 — Bring back "Coach Says" on the phone front page.** Phone > Today:
  restore the "Coach Says" surface on the front page.
- [x] **P4 — "Recommended for you" height is fixed and reserved.** Phone > Today:
  fix the height of "Recommended for you" and reserve that space so loading its
  content does not make the page layout jump.

## Watch — Yoga

- [x] **YG1 — Routine preview shows two lines each for English and Sanskrit.**
  Watch > Yoga > routine (pick a routine) > preview: exercises currently show one
  line of English text and one line of Sanskrit; allow TWO lines of English and
  TWO lines of Sanskrit.
- [x] **YG2 — Active yoga removes duplicate pose names under the picture.** Watch >
  Yoga > active workout: remove the workout/pose English name and Sanskrit name
  under the picture because they duplicate what is already in the title.
- [x] **YG3 — Active yoga info button responds instantly.** Watch > Yoga > active
  workout: tapping the info button must open asana information immediately rather
  than lagging; investigate the cause and remove the slow path.
- [x] **YG4 — Completing/exiting early stops the yoga timer and poses.** Watch >
  Yoga > Complete: after finishing, even when exiting early, the timer and pose
  progress must stop; nothing may keep ticking or incrementing on the Complete
  screen.
- [x] **YG5 — Leaving Yoga Complete returns to the Watch home face.** Watch > Yoga >
  Complete: tapping Done/leaving the Complete screen must return to the Watch
  home face, not back to the yoga routine detail face.

## Watch — Cardio intervals

- [x] **C6 — Intervals work/rest header, name, timer and skip layout.** Watch >
  Cardio > Intervals: the work/rest "round m of n" text must not overwrite the
  interval name. The name must read "<cardio-type>: <interval-name>" (for example
  "Cycle: Tabata") and tickertape when long. Move the round text down below the
  interval-name text, reduce the timer font to make space, and move the floating
  `>>` skip control to the top right so it does not overwrite content.

## Watch — Boxing

- [x] **BX1 — Rounds row uses the Work/Rest layout.** Watch > Boxing setup: replace
  the wide Rounds card with a row matching Work/Rest: label "Rounds", a white
  circle button named "Set", then a green selected circle button showing the
  current value (defaulting to "8") that is non-clickable. Tapping "Set" opens the
  Rounds picker face, whose title is "Rounds".
- [x] **BX2 — Boxing active workout shows the current clock time upper right.**
  Watch > Boxing > active workout: the current wall-clock time must be visible in
  the upper-right corner at all times.
- [x] **BX3 — Remove the floating ">>" on Boxing active workout.** Watch > Boxing >
  active workout: remove the floating `>>` skip control because skip is already
  available on the Controls page.

## Watch — General titles, toolbar alignment and clock

- [x] **WT1 — Top-left titles align with the upper-right clock.** Watch in general:
  nearly every page (Controls, Boxing, Heart rate, etc.) puts the top-left title
  far below the clock with too much top margin. The title must sit on the same
  top line/font baseline as the system clock, and the clock must always remain
  visible in the upper right so the user does not lose track of time.
- [x] **WT2 — Exercise-detail toolbar title tickertapes.** Watch > routine >
  exercise details: when the exercise name in the top toolbar is too long and
  gets cut off, it must scroll as a tickertape so the full exercise name is
  readable.
- [x] **WT3 — Remove routine exercise-list chevrons.** Watch > routine > exercise
  list: remove the trailing `>` chevron because it cuts off too much of the row;
  the row remains directly tappable to open details.
- [x] **WT4 — Set-entry top margin and exercise name space.** Watch > set entry:
  reduce the excessive top margin above the exercise name, and stop cutting off
  the exercise name—give it enough room for two lines or tickertape.

## Watch — Cardio warm-up/cooldown

- [x] **CW1 — Remove floating ">>" from cardio warm-up/cooldown faces.** Watch >
  cardio > warm-up (and cool-down) intervals: remove the floating `>>` icon
  because the skip action already exists in the centered controls below.

## Acceptance / audit paths

1. Phone Calendar: tap arbitrary days -> only highlight changes, no day/time sheet;
   tap "+" -> dropdown lists Strength, Yoga, Cardio.
2. Phone Today: Coach Says is visible on the front page; Recommended for you
   keeps a fixed reserved height so load state does not shift the layout.
3. Watch Yoga routine preview: English and Sanskrit each allow two lines.
4. Watch Yoga active: no duplicate English/Sanskrit names under the picture; info
   opens asana details instantly; Complete freezes timer/pose count even on early
   exit; Done returns to the Watch home face.
5. Watch Boxing setup: Rounds row shows label, white "Set" circle, green current
   value (default 8) non-interactive; Set opens Rounds titled picker. Active boxing
   shows clock upper right and has no floating `>>`.
6. Watch all pages: top-left title aligns with the clock on the same top line; clock
   stays upper right. Long exercise-detail titles tickertape. Routine exercise
   rows have no `>` chevron. Set entry has reduced top margin and a readable
   two-line/ticker exercise name.
7. Watch cardio intervals: work/rest face shows "<cardio-type>: <interval-name>"
   as the title (tickertape if long), round text clear below it, smaller timer,
   and top-right floating `>>` that does not overlap content.
8. Watch cardio warm-up/cooldown: no floating `>>`; centered skip remains.
