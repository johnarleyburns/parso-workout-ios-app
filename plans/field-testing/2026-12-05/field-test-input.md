# Field test input — 2026-12-05

Verbatim owner request. This is the acceptance checklist for the PR; audit every
line against the shipped diff/test evidence before declaring the PR ready, and
repeat the audit until no gaps remain.

1. Quick Lift icon for both watch and phone should have barbells/dumbbell.
2. Remove Coach says section from Workout Plan and Workout pages and its calculator for these pages.
3. Remove Coach's Lift from watch and phone workout list options.
4. Phone > Workout > Recent section should have "Recent" be the same font size as the exercises below it, and the exercises below it should be instead of pills, a single picker with all the recent exercises in alphabetical order taking up the full width except there should be room for a + button on the right to add that exercise in the picket to our current exercise list.
5. Phone > Workout should have a new section named "Rep Scheme" before the first exercise in the list and below the section header should be a full width picker that lets you scroll all our different rep schemes (5-5-5, 8-8-8, 12-10-8, 12-10-8-6, etc also add 10x1 and 20x1 as these are olympic weightlifting schemes where you do a bunch of one-rep sets) the default should be whatever the last workout in hisotry used or if none then 8-8-8, whatever you scroll to in the picker becomes the new default rep scheme for all exercises we haven't started or added yet in the workout (existing exercises are not affected) and also add rep scheme to the top of the exercise list in the watch > workout face.
6. Remove phone > workout > Edit Plan I don't find that useful.
7. Phone > Workout > remove the "+" button on a collapsed exercise and make the expand/collapse the FINAL toolbar item on the exercise row and move the "..." overflow to the left of it.
8. Phone > Workout > exercise when I click to expand the exercise, show the number of sets in my current rep scheme (default is the current workout rep scheme if exercies hasnet' been started yet) already prefilled with the weight/reps as we expect beneath the plan and last time, all of these should have a "blank" unfilled checkbox to the right (which should be square not round) and when you check it then the check appears and it goes to the next set surrounded with dashes if we still have sets in this current rep scheme for that exercise, otherwise it AUTOMATICALLY highlights the first set of the next exercise with the next exercise expanded with the current rep scheme and default weight/reps (collapsing the current exercise and auto-advancing to the next exercise, essentially), unless it's the final set of the final exercise in which case it should popup the End Workout? dialog just like pressing the "<stop icon>" button.
9. I want the exact same behavior as just described on the phone to be on the watch as well (but with the watch interface).
10. On the watch we need workout exercise have the circular progress ring completion to be based on how many sets i've don on the current rep scheme.
11. On the watch the rest workout Lift! text is way too large and needs to be much smaller so it fits within the circle.
12. On the watch > workout > set entry the weight and rep text boxes have way too much vertical top padding and a little too much vertical bottom padding also this same problem exists on the rest workout screen.
13. On the watch workout face some of the times the clock time at the upper right is different font /format and sometimes repeated on the left as well it needs to always just be on the upper right in the same font size and with the circle as the BPM / time elapsed watch face.
14. The watch home face exercise list text is much too big it needs to be smaller and with less top and bottom padding so I can read more of the text, same issue with the exercise list on workout in the watch needs to be smaller and with less top and bottom padding.
15. Phone > Workout many of my exercie names are quite long so I always need two rows of exercise name visible both in expanded and collapsed view both for completed and uncompleted exercises and in the "Log Set" miniplayer.
16. Fix all of these in a single PR and shepherd through all the way until a new testflight build is ready.
