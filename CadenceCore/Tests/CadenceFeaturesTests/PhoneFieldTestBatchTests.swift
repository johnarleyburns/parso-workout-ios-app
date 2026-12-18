import Foundation
import Testing

/// Field-test batch: source-level contracts for SwiftUI-only changes that the
/// headless suite cannot render. Each test names the visible behavior it locks.
struct PhoneFieldTestBatchTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func position(of marker: String, in source: String) throws -> Int {
        let range = try #require(source.range(of: marker), "\(marker) not found")
        return source.distance(from: source.startIndex, to: range.lowerBound)
    }

    @Test func progressLiftsPickerUsesTheWordInsteadOfTheBarbellIcon() throws {
        let strength = try source("Cadence/Cadence/Features/Progress/ProgressStrengthChartView.swift")
        #expect(!strength.contains("dumbbell.fill"))
        #expect(strength.contains("Text(\"Lifts\")"))
    }

    @Test func workoutPlanHasNoEmptyAddExerciseCard() throws {
        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        #expect(!editor.contains("emptyPlanCard"))

        let header = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
        #expect(!header.contains("emptyPlanCard"))
        #expect(!header.contains("editor.emptyPlanAddExercise"))
        #expect(header.contains("yourWorkoutHeader"))
    }

    @Test func suggestExerciseMovesSelectionCopyBehindWhyAndUsesToolbarActions() throws {
        let suggest = try source("Cadence/Cadence/Features/Home/SuggestExerciseView.swift")
        #expect(suggest.contains("ToolbarItemGroup(placement: .topBarTrailing)"))
        #expect(suggest.contains("suggestExercise.findExercise"))
        #expect(suggest.contains("suggestExercise.another"))
        #expect(suggest.contains("magnifyingglass"))
        #expect(suggest.contains("arrow.clockwise"))
        #expect(!suggest.contains("CadenceActionButton(title: String(localized: \"Find Exercise\")"))
        #expect(!suggest.contains("CadenceActionButton(title: String(localized: \"Suggest Another\")"))
        #expect(suggest.contains("DisclosureGroup(\"Why this exercise?\")"))
        #expect(!suggest.contains("DisclosureGroup(\"WHY: this exercise\")"))

        let why = try position(of: "DisclosureGroup(\"Why this exercise?\"", in: suggest)
        let selection = try position(of: "Text(selectionSummary(for: exercise))", in: suggest)
        #expect(why < selection,
                "The selected-for-your-workout copy belongs inside Why this exercise?")
    }

    @Test func quickLiftOffersRoutinesAbovePreviousWorkouts() throws {
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+AdaptiveLayout.swift")
        let routine = try position(of: "session.useRoutine", in: actions)
        let previous = try position(of: "session.usePrevious", in: actions)
        #expect(routine < previous, "Use a Workout Routine belongs above Use Previous Workout")
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("WorkoutRoutinePicker"))
        #expect(rendering.contains("WorkoutRepository.apply(plan, to: session"))
    }

    @Test func activeWorkoutUsesSwipeDeleteAndKeepsInfoAdjacentToTheChevron() throws {
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
            + (try source("Cadence/Cadence/Features/Train/ExerciseCardView+Header.swift"))
        #expect(!card.contains("@State private var isEditing"))
        #expect(!card.contains("exercise.edit."))
        #expect(!card.contains("Text(isEditing ? \"Done\" : \"Edit\")"))
        #expect(card.contains("onInfo"))
        #expect(card.contains("exercise.info."))
        #expect(card.components(separatedBy: "swipeToDelete").count - 1 >= 2)
        #expect(card.contains("setToDelete = set"))

        let swipe = try source("Cadence/Cadence/Features/Shared/SwipeToDelete.swift")
        #expect(swipe.contains("DragGesture"))
        #expect(swipe.contains("simultaneousGesture"))

        let redesign = try source("Cadence/Cadence/Features/Train/SessionView+RedesignUI.swift")
        #expect(redesign.contains("onInfo:"))
    }

    @Test func deletingTheLastSetKeepsTheExerciseInTheWorkout() throws {
        let state = try source("Cadence/Cadence/Features/Train/SessionView+State.swift")
        #expect(state.contains("keepExercisePlanned: true"))

        let redesign = try source("Cadence/Cadence/Features/Train/SessionView+RedesignUI.swift")
        #expect(redesign.contains("keepExercisePlanned: true"))
    }

    @Test func previousWorkoutLoadsAnEmptyExercisePlan() throws {
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("copyExercisePlan(from: past, into: session, in: context)"))
        #expect(!rendering.contains("copyWorkout(from: past, into: session"))
    }

    @Test func setEntryUsesLogAndTheTightSectionGap() throws {
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
        #expect(editor.contains("Text(verbatim: config.isEditing ? String(localized: \"Save\") : String(localized: \"Log set\"))"))
        #expect(!editor.contains("Text(\"Log Set\")"))
        #expect(editor.contains("LayoutMetrics.setEditorFooterGap"))
    }

    @Test func rpeBadgeKeepsAFixedColumn() throws {
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        let start = try #require(card.range(of: "private func rpeBadge"))
        let snippet = String(card[start.lowerBound...].prefix(700))
        #expect(snippet.contains(".frame(width: SetCol.rpe)"))
    }

    @Test func restTimerDrivesTheTopLevelWorkRestHeader() throws {
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        let start = try position(of: "onChange(of: rest.isRunning)", in: rendering)
        let tail = String(rendering[rendering.index(rendering.startIndex, offsetBy: start)...].prefix(700))
        #expect(tail.contains("timers.beginRest(now: Date())"))
        #expect(tail.contains("timers.beginWork(now: Date())"))
    }

    @Test func guidedPhasesStartWithOneImmediateBeep() throws {
        let overlay = try source("Cadence/Cadence/Features/Shared/GuidedPhaseOverlay.swift")
        #expect(overlay.contains("WorkoutCues.singleStart(enabled: soundsEnabled)"))
        #expect(!overlay.contains("WorkoutCues.startBeepSequence"))
    }

    @Test func strengthSummaryCollapsesIntensityAndExercisesAndDropsVolumeAndReps() throws {
        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        #expect(!summary.contains("Total Volume"))
        #expect(!summary.contains("Total Reps"))
        #expect(summary.contains("intensityExpanded = false"))
        #expect(!summary.contains("exercisesExpanded"))
        #expect(summary.contains("DisclosureGroup(isExpanded: $intensityExpanded)"))
        #expect(summary.contains("showsHeader: false"))

        let exercises = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Strength.swift")
        #expect(!exercises.contains("DisclosureGroup"))
        #expect(exercises.contains("ForEach(data.exercises"))

        #expect(summary.contains("ViewThatFits(in: .horizontal)"))
        let duration = try position(of: "String(localized: \"Duration\")", in: exercises)
        let sets = try position(of: "String(localized: \"Sets\")", in: exercises)
        #expect(duration < sets, "Sets takes the old Total Volume slot")
    }
}
