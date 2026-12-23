import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
@testable import CadenceFeatures

/// Structural contracts for the Quick Lift/Quick Cardio launcher, Find Exercise,
/// Coach's Exercise, and the larger iPad grids. Rendered behavior is covered by
/// the PR's device checklist because this repository has no UI test target.
struct QuickStartAndAdaptiveLayoutPresentationTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func quickLiftOpensTheRoutinePageBeforeStartingAndQuickCardioShowsItsPickerFirst() throws {
        let launch = try source("Cadence/Cadence/Features/Home/HomeView+Launch.swift")
        let quickLiftFile = try source("Cadence/Cadence/Features/Home/HomeView+QuickLift.swift")
        let liftStart = try #require(quickLiftFile.range(of: "func startQuickLift()"))
        let liftEnd = try #require(quickLiftFile.range(of: "func startQuickLift(plan: WorkoutPlan?, ladder: [Int]?)"))
        let quickLift = String(quickLiftFile[liftStart.lowerBound..<liftEnd.lowerBound])
        #expect(quickLift.contains("quickLiftPresented = true"))
        #expect(!quickLift.contains("launch("))
        #expect(!quickLift.contains("hrGateKind"))
        #expect(!quickLift.contains("presentWarmup"))
        #expect(!quickLift.contains("pending ="))

        let selectedStart = try #require(quickLiftFile.range(of: "func startQuickLift(plan: WorkoutPlan?, ladder: [Int]?)"))
        let selectedLift = String(quickLiftFile[selectedStart.lowerBound...])
        #expect(selectedLift.contains("materializePlan(editable)"))
        #expect(selectedLift.contains("let effectiveLadder = ladder ?? plan?.repLadder"))
        #expect(selectedLift.contains("session.plannedRepLadder = effectiveLadder"))
        #expect(selectedLift.contains("startCue: .single"))

        let picker = try source("Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift")
            + (try source("Cadence/Cadence/Features/Train/QuickLiftRoutineBuilderView.swift"))
        #expect(picker.contains("Select a routine below to begin."))
        #expect(picker.contains("Custom Routines"))
        #expect(picker.contains("Empty Routine"))
        #expect(picker.contains("Create My Own Routine"))
        #expect(picker.contains("Start from an empty routine"))
        #expect(picker.contains("Start from a copy"))
        #expect(picker.contains("RoutineDetailView(plan: plan, onStart:"))
        #expect(picker.contains(".swipeActions"))
        #expect(!picker.contains("routine.info"))

        let cardioStart = try #require(launch.range(of: "func startQuickCardio()"))
        let cardioEnd = try #require(launch.range(of: "func startQuickStartStrength()"))
        let quickCardio = String(launch[cardioStart.lowerBound..<cardioEnd.lowerBound])
        #expect(quickCardio.contains("cardioPickerPresented = true"))
        #expect(!quickCardio.contains("launch(.timer(.other)"))
        #expect(!quickCardio.contains("hrGateKind"))
        #expect(!quickCardio.contains("preWorkoutCountdown"))
        #expect(!quickCardio.contains("startOutdoorWithGoal"))

        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("onQuickLift"))
        #expect(controls.contains("onQuickCardio"))
        #expect(controls.contains("onCardio"))
        #expect(controls.contains("case strength, cardio, yoga"))
        #expect(!controls.contains("case strength, routines, run, walk, yoga, cycle"))
        #expect(!controls.contains("HomeStartList.rows(recentCardio:"))
        #expect(!controls.contains("All activities"))
        #expect(controls.contains("Text(\"Easy options\")"))
        #expect(controls.contains("home.start.easyOptions"))
        #expect(controls.contains("LazyVGrid"))
    }

    @Test func findAndCoachsExerciseAreSeparateWorkoutActions() throws {
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(!actions.contains("session.findExercise"))
        #expect(!actions.contains("magnifyingglass"))
        let addExercise = try source("Cadence/Cadence/Features/Train/SessionView+AddExercise.swift")
        #expect(addExercise.contains("session.coachExercise"))
        #expect(addExercise.contains("wand.and.stars"))

        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(picker.contains("autoFocusSearch"))
        #expect(picker.contains("directPick"))
        #expect(picker.contains("searchFocused"))
        #expect(picker.contains("usesFindLayout"))
        #expect(picker.contains("if case .picker(.add) = mode, directPick"))

        let pickerContent = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift")
        #expect(pickerContent.contains("if usesFindLayout && trimmedQuery.isEmpty"))
        #expect(pickerContent.contains("forYouSections"))

        let addSection = try source("Cadence/Cadence/Features/Train/SessionView+AddExercise.swift")
        #expect(!addSection.contains("Label(\"Add exercise\", systemImage: \"plus\")"))
        #expect(addSection.contains("Text(\"Add exercise\")"))

        let suggest = try source("Cadence/Cadence/Features/Home/SuggestExerciseView.swift")
        #expect(suggest.contains("let title: String"))
        #expect(suggest.contains(".navigationTitle(title)"))

        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("autoFocusSearch: true"))
        #expect(rendering.contains("directPick: true"))

        let support = try source("Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift")
        #expect(support.contains("Coach's Exercise"))
    }

    @Test func ipadUsesTwoColumnsForHomeExerciseListsAndMuscleMaps() throws {
        let equipment = try source("Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift")
        #expect(equipment.contains("AdaptiveGridLayout.columnCount"))
        #expect(equipment.contains("AdaptiveGridLayout.rows"))

        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(picker.contains("AdaptiveGridLayout.columnCount"))
        let pickerRows = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift")
        #expect(pickerRows.contains("AdaptiveGridLayout.rows"))

        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(home.contains("isRegularWidth"))
        #expect(home.contains("coachSaysPanel"))
        #expect(home.contains("homeWeeklyCoachHistory"))
        #expect(!home.contains("thisWeekPanel"),
                "This Week progress belongs on Progress, not Home")
        #expect(home.contains("homeWeeklyCoachHistory"))

        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(!scroll.contains("HomeMuscleMapPairView"),
                "Today is simplified to the recommendation/weather card plus Strength and Cardio")

        let compact = try source("Cadence/Cadence/Features/Home/TodayMuscleCoverageCard.swift")
        #expect(compact.contains("HomeMuscleMapView"))
        #expect(compact.contains("mapColumn(title: \"Front\""))
        #expect(compact.contains("mapColumn(title: \"Back\""))
        #expect(!compact.contains("ProgressView(value:"))

        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView+WeeklyProgress.swift")
        #expect(progress.contains("ProgressWeeklyIntentCard"))
        #expect(try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
            .contains("progressWeeklyHeader"))

        let maps = try source("Cadence/Cadence/Features/Home/HomeMuscleMapPairView.swift")
        #expect(maps.contains("mapColumn(title: \"Front\", panel: .front"))
        #expect(maps.contains("mapColumn(title: \"Back\", panel: .back"))
        #expect(maps.contains("lockedPanel: panel"))
    }

    @Test func setEntryShowsAFullWidthPartnerSelectorFirst() throws {
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
        let panels = try source("Cadence/Cadence/Features/Train/InlineSetEditorView+Panels.swift")
        let combined = editor + panels
        #expect(editor.contains("if config.hasPartners"))
        #expect(editor.contains("performerTopSelector"))
        #expect(combined.contains("setEditor.performer.top"))
        #expect(combined.contains("Who did this set?"))
        #expect(panels.contains("minHeight: 56"))
    }

    @Test func allCoachSaysPreviewsReserveFourLinesBeforeTextArrives() throws {
        let view = try source("Cadence/Cadence/Features/Shared/CoachSaysView.swift")
        #expect(view.contains("CoachSaysPreviewMetrics"))
        #expect(view.contains("lineLimit(CoachSaysPreviewMetrics.lineLimit)"))
        #expect(view.contains("coachSays.placeholder"))
    }

    @Test func watchHasFindExerciseAndCoachsExerciseModes() {
        #expect(WatchAddExerciseMode.find.pageTitle == "Find")
        #expect(WatchAddExerciseMode.coach.pageTitle == "Coach's Pick")
        #expect(WatchAddExerciseMode.find.showsSearch)
        #expect(!WatchAddExerciseMode.coach.showsSearch)
        #expect(WatchAddExerciseMode.coach.showsSuggestAnother)
    }
}
