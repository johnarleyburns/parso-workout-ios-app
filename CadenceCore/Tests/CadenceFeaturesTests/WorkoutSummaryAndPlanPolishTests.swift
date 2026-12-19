import Foundation
import Testing
import CadencePhoneFeatures

/// Field-test batch: post-workout Done behavior, Workout Plan density, plan/last
/// time lines, bodyweight helper copy, and expandable zero-set exercises.
struct WorkoutSummaryAndPlanPolishTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func workoutPlanRowsUseTighterSharedMetrics() throws {
        #expect(LayoutMetrics.planRowPadding == 10)
        #expect(LayoutMetrics.planRowSpacing == 8)

        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        // Cladiron §2 card rhythm: 12 pt between cards, 8 pt content gap.
        #expect(editor.contains("spacing: CadenceTheme.cardSpacing"))

        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(editing.contains("LayoutMetrics.planRowPadding"))
        #expect(editing.contains("workoutPlanRowCard"))
    }

    @Test func expandedExercisesShowPlanThenLastTime() throws {
        let planRow = try source("Cadence/Cadence/Features/Home/CompactExerciseRow.swift")
        #expect(planRow.contains("Plan:"))
        #expect(planRow.contains("Last time:"))
        #expect(planRow.contains("Plan: \\(ownerLine)"))

        let liveCard = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        #expect(liveCard.contains("plannedSetsText"))
        #expect(liveCard.contains("Plan:"))

        let liveSession = try source("Cadence/Cadence/Features/Train/SessionView+RedesignUI.swift")
        #expect(liveSession.contains("plannedSetsText:"))
    }

    @Test func emptyPlannedExercisesCanExpandAndShowPlanAndHistory() throws {
        let session = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(session.contains("expandedPlannedNames"))
        #expect(session.contains("chevron.down"))
        #expect(session.contains("Plan:"))
        #expect(session.contains("Last time:"))
        #expect(session.contains("togglePlannedExpansion"))

        let helpers = try source("Cadence/Cadence/Features/Train/SessionView+PlannedExercises.swift")
        #expect(helpers.contains("func plannedPlanText"))
        #expect(helpers.contains("func plannedLastTimeText"))
        #expect(helpers.contains("func togglePlannedExpansion"))
    }

    @Test func bodyweightHintIsShortened() throws {
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
            + (try source("Cadence/Cadence/Features/Train/InlineSetEditorView+Weight.swift"))
        #expect(editor.contains("Bodyweight - added weight only"))
        #expect(!editor.contains("Bodyweight movement"))
    }

    @Test func phonePostWorkoutDoneSavesAndReturnsHome() throws {
        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        #expect(summary.contains("CadenceToolbarIconButton(systemImage: \"checkmark\", label: \"Done\")"))
        #expect(summary.contains("summary.done"))
        #expect(!summary.contains("Discard"))

        let root = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(root.contains("active.finishedSummary = nil"))
        #expect(root.contains("selection = .home"))
        #expect(root.contains("context.save()"))

        for path in [
            "Cadence/Cadence/Features/Intervals/IntervalView.swift",
            "Cadence/Cadence/Features/Cardio/RecordCardioView.swift",
            "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift",
            "Cadence/Cadence/Features/Cardio/SwimRecordView.swift"
        ] {
            let source = try source(path)
            #expect(source.contains("rootTabSelection"), "\(path) must return to Home")
            #expect(source.contains(".home"), "\(path) must select the Home tab")
            #expect(source.contains("onDone"), "\(path) must expose Done")
        }
    }

    @Test func watchPostWorkoutSummariesUseDoneAndSave() throws {
        let cardio = try source("Cadence/Cadence Watch App Watch App/WatchCardioSummaryView.swift")
        #expect(cardio.contains("Button(\"Done\")"))
        #expect(!cardio.contains("Discard"))
        #expect(cardio.contains("onDone"))

        let interval = try source("Cadence/Cadence Watch App Watch App/WatchIntervalView.swift")
            + (try source("Cadence/Cadence Watch App Watch App/WatchIntervalSummaryView.swift"))
        #expect(interval.contains("Button(\"Done\")"))
        #expect(!interval.contains("Discard"))
        #expect(interval.contains("finishCardioSession(save: true)"))

        let strength = try source("Cadence/Cadence Watch App Watch App/WatchStrengthSummaryView.swift")
        #expect(strength.contains("Button(\"Done\")"))
        #expect(!strength.contains("Discard"))
    }
}
