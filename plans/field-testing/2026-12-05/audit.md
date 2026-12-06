# Field test 2026-12-05 — requirement audit

Source: `field-test-input.md` in this directory. Audit every item against the
shipped diff and the headless suite; repeat after CI/device feedback.

| # | Requirement | Production entry point | Regression / evidence |
|---|-------------|------------------------|-----------------------|
| 1 | Quick Lift icon is a dumbbell on phone + Watch | `HomeWorkoutStartChoice.strength(.quick).symbol` | `HomeStartListTests.quickActionsDoNotUseTheWorkoutPlanPath`, `FieldTestBatch6Tests.quickLiftUsesADumbbellOnPhoneAndWatch` |
| 2 | Remove Coach says from Workout Plan + live Workout and their calculators | `WorkoutPlanEditor+Header.swift`, `SessionView+Rendering.swift`; deleted `SessionCoachSays.swift`, removed `CoachSaysContexts.plan` | `CoachSaysPresentationTests.coachSaysAppearsOnEveryRequestedPhoneSurface`, `.workoutPlanAndLiveWorkoutDroppedTheirCoachCalculators`, `FieldTestBatch6Tests.coachSaysIsGoneFromPlanAndLiveWorkout` |
| 3 | Remove Coach's Lift from phone + Watch workout lists | `HomeWorkoutStartChoice.allChoices`, `HomeStartList.rows` | `HomeStartListTests`, `HomeWorkoutStartChoiceTests`, `WatchHomeWorkoutSelectionTests`, `FieldTestBatch6Tests.coachsLiftIsNotAWorkoutListOption` |
| 4 | Recent = one alphabetical picker + trailing add button; same title size as exercises | `SessionView+NextUp.addExerciseSection` | `PhoneFieldTestLayoutGuardTests.recentExercisesAreOneAlphabeticalPickerWithAnAddButton`, `FieldTestBatch6Tests.recentExercisesAreOnePickerAndAddButton`; `SessionViewModel.recentExerciseNames` already sorts |
| 5 | Rep Scheme section above first exercise, wheel of schemes incl. 10×1/20×1, last-used default, new default only for unstarted, Watch face too | `SessionRepSchemeSection`, `WorkoutRepScheme`, `RepSchemePreset.sessionPresets`, `WatchStrengthHomeView` | `WorkoutRepSchemeTests`, `SessionRenderModelTests.plannedOnlyExerciseBuildsAFullCardWithRepSchemeRows`, `.signatureChangesWhenTheWorkoutRepSchemeChanges`, `FieldTestBatch6Tests.repSchemeCatalog…`, `.repSchemeSectionSitsAboveTheFirstExercise`, `.watchWorkoutFaceCarriesTheRepSchemePicker` |
| 6 | Remove phone Workout > Edit Plan | `WorkoutOptionsAction`/`WorkoutOptionsSheet` | `PhoneSetEntryAndDraftStartTests.workoutOverflowUsesAStableFullHeightSheet`, `FieldTestBatch6Tests.editPlanIsGoneFromTheWorkoutOverflow` |
| 7 | No + on a collapsed exercise; overflow then expand/collapse as the final row item | `ExerciseCardView.headerRow`, `SessionView+Actions.plannedCard`, removed header add-set | `PhoneFieldTestLayoutGuardTests.addSetLivesBelowTheRowsNotInTheHeaderToolbar`, `FieldTestBatch6Tests.exerciseRowEndsWithExpandAndKeepsOverflowToItsLeft` |
| 8 | Expanded exercise shows current-scheme rows with prefilled load/reps; blank square check; dash next row; auto-advance/collapse; final-set End dialog | `ExerciseCardView+QuickLog`, `SessionView+NextUp.logPendingSetV2/advanceAfterLoggingExercise`, `SessionView+Rendering` end dialog | `PhoneFieldTestLayoutGuardTests.pendingSetRowsUseAOneTapCheck`, `FieldTestBatch6Tests.pendingSetUsesASquareCheckboxAndAdvances` |
| 9 | Same behavior on Watch | `WatchStrengthFlowModel.logSet/logCurrentSet`, Watch end alert | `WatchStrengthFlowModelTests.seededRepSchemeDrivesWatchProgressAndCanBeChanged`, `.finalSetOfTheFinalExerciseRaisesTheEndPromptOnTheWatch`, `FieldTestBatch6Tests.watchUsesTheSameSchemeDrivenCompletionAndEndPrompt` |
| 10 | Watch progress ring counts current-scheme sets | `WatchSetCard.plannedWorkingSets` ladder fallback, `WatchWorkoutExerciseRowPresentation` | same Watch flow tests + `FieldTestBatch6Tests.watchUses…` |
| 11 | Watch Rest “Lift!” much smaller inside ring | `WatchRestView.ring` | `WatchFieldTestLayoutGuardTests.watchRestRingAndTimerAreCompact`, `FieldTestBatch6Tests.watchRestAndSetEntryAreCompact` |
| 12 | Watch set-entry/rest fields less vertical padding | `WatchMetricField`, `WatchSetEntryPresentation.fieldTopSpacing` | `WatchFieldTestLayoutGuardTests.setEntryIsTightAndLogsWithAnUnboxedCheckbox`, `WatchFieldTestBatchTests`, `FieldTestBatch6Tests.watchRestAndSetEntryAreCompact` |
| 13 | Wall clock only via system top-right; circle face shows BPM/elapsed | removed `WatchToolbarClock` usage; `WatchStrengthPages` ring center | `WatchFieldTestLayoutGuardTests.watchSetEntryLeavesTheWallClockToTheSystemStatusBar`, `.planPageKeepsNavigationChromeAndCarriesTheRepScheme`, `FieldTestBatch6Tests.watchLeavesTheWallClockToTheSystemStatusBar` |
| 14 | Watch home/workout lists smaller type + tighter rows | `WatchHomeStartControls`, `WatchStrengthHomeView` | `WatchFieldTestLayoutGuardTests.homeRows…`, `.planPage…`, `FieldTestBatch6Tests.watchListsUseSmallerTypeAndTighterRows` |
| 15 | Long phone exercise names get two lines in expanded/collapsed and Log Set miniplayer | `ExerciseCardView.headerRow`, `SessionView+DockViews.NextUpDock`, planned rows | `FieldTestBatch6Tests.longExerciseNamesGetTwoLinesOnPhone` |
| 16 | Single PR through to a TestFlight build | branch/PR + post-merge `ios.yml` | PR URL/check status and exact version/build reported in the PR and to the owner |

## Interpretation notes

- “Existing exercises are not affected” is implemented as **started exercises**
  keep the scheme they began with. Exercises already added but not started
  follow the new workout default, which is what the expanded-card requirement
  (“current workout rep scheme if the exercise hasn’t been started yet”) asks
  for. This is locked by `WorkoutRepSchemeTests.changingTheSchemeFreezesStartedExercisesAndUpdatesUnstartedOnes`.
- The Watch picker and phone wheel share `RepSchemePreset.sessionPresets`.
- Deleting Coach says from these two pages does not remove the Home, Progress,
  summary, or cardio Coach says surfaces.
