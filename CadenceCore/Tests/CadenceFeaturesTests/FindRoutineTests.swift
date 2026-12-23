import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

@Suite("Find routines")
struct FindRoutineTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func group(_ name: String, planID: String, planName: String,
                       movement: String, citationID: String) -> WorkoutRoutineGroup {
        let citation = Citation(id: citationID, authors: "Test", year: 2024,
                                title: "Test citation", source: "Test", url: "https://example.com")
        return WorkoutRoutineGroup(
            info: RoutineInfo(id: "group-\(planID)", groupName: name,
                              summary: "Summary", citations: [citation]),
            plans: [WorkoutPlan(id: planID, name: planName, source: .strengthPreset,
                                scheme: .strength,
                                items: [PlanItem(id: 0, movement: movement, reps: 5,
                                                 targetSets: 5)])])
    }

    @Test func filterMatchesRoutineNamesAndExerciseNames() {
        let bench = group("Push", planID: "push", planName: "Bench Day",
                          movement: "Bench Press", citationID: "citation.push")
        let legs = group("Pull", planID: "legs", planName: "Squat Day",
                         movement: "Back Squat", citationID: "citation.legs")

        let byExercise = RoutineBrowserFilter.groups([bench, legs], matching: "squat")
        #expect(byExercise.map(\.id) == ["group-legs"])
        #expect(byExercise.first?.plans.map(\.id) == ["legs"])
        #expect(byExercise.first?.info.citations.map(\.id) == ["citation.legs"])

        let byRoutine = RoutineBrowserFilter.groups([bench, legs], matching: "bench day")
        #expect(byRoutine.map(\.id) == ["group-push"])
    }

    @Test func filterReturnsEveryGroupForAnEmptyQuery() {
        let bench = group("Push", planID: "push", planName: "Bench Day",
                          movement: "Bench Press", citationID: "citation.push")
        let legs = group("Pull", planID: "legs", planName: "Squat Day",
                         movement: "Back Squat", citationID: "citation.legs")

        #expect(RoutineBrowserFilter.groups([bench, legs], matching: "   ").count == 2)
        #expect(RoutineBrowserFilter.names(["A", "B"], matching: "").count == 2)
    }

    @Test func customRoutineNamesFilterCaseInsensitively() {
        let names = ["Push Day", "Leg Day", "Full Body"]
        #expect(RoutineBrowserFilter.names(names, matching: " push ") == ["Push Day"])
        #expect(RoutineBrowserFilter.names(names, matching: "day") == ["Push Day", "Leg Day"])
        #expect(RoutineBrowserFilter.names(names, matching: "missing").isEmpty)
    }

    @Test func findHasExerciseAndRoutinePillsAndBothRoutineRoutes() throws {
        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(picker.contains("FindContentKind"))
        #expect(picker.contains("case exerciseInfo(String)"))
        #expect(picker.contains("case routine(String)"))
        #expect(picker.contains("case customRoutine(UUID)"))
        #expect(picker.contains("strengthRoutines"))
        #expect(picker.contains("poses"))
        #expect(picker.contains("yogaRoutines"))

        let pills = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Routines.swift")
        #expect(pills.contains("find.content.exercises"))
        #expect(pills.contains("find.content.strengthRoutines"))
        #expect(pills.contains("find.content.poses"))
        #expect(pills.contains("find.content.yogaRoutines"))
        #expect(pills.contains("compact: true"))
        #expect(pills.contains("Strength routines"))
        #expect(pills.contains("Yoga routines"))
        #expect(pills.contains("RoutineBrowserFilter.groups"))
        #expect(pills.contains("WorkoutRoutineCatalog.all"))
        #expect(pills.contains("find.routine.new"))
        #expect(pills.contains("find.customRoutine."))
        #expect(picker.contains("$0.deletedAt == nil"),
                "a soft-deleted routine must disappear from Find until it is restored")

        let yoga = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Yoga.swift")
        #expect(yoga.contains("find.yogaPose"))
        #expect(yoga.contains("find.yogaRoutine"))
        #expect(yoga.contains("My yoga routines"))
        #expect(yoga.contains("YogaPoseBrowserRow("))
        #expect(yoga.contains("find.yogaPose.new"))
        #expect(yoga.contains("find.yogaPose.toggleAll"))
        #expect(yoga.contains("find.yogaRoutine.new"))
        #expect(yoga.contains("activeYogaCatalog"))

        let controls = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Controls.swift")
        #expect(!controls.contains("addToDraftButton"),
                "Find exercises are informational; planning goes through routines")
        let catalog = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift")
        #expect(catalog.contains("find.exercise.new"))
        #expect(catalog.contains("creator = .exercise"))
        #expect(controls.contains("muscleRoles:"))
        #expect(controls.contains("customPhotoCount:"))
    }

    @Test func routineDetailExposesExerciseInfoAndCopyWithoutEditingTheSource() throws {
        let detail = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
        #expect(detail.contains("onOpenExercise"))
        #expect(!detail.contains("routine.exercise.info."))
        #expect(detail.contains("routine.exercise.showDetails."))
        #expect(detail.contains("routine.exercise.toggle."))
        #expect(detail.contains("routineCoverageSection"))
        #expect(!detail.contains("ExercisePhotoExpansionRow("))
        #expect(detail.contains("onCopy"))
        #expect(detail.contains("routine.copy"))
        #expect(!detail.contains("CustomRoutineStore"))
        let coverage = try source("Cadence/Cadence/Features/Library/RoutineDetailView+Coverage.swift")
        #expect(coverage.contains("RoutineMuscleCoverageView"))
        #expect(coverage.contains("routine.muscleCoverage.toggle"))

        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        #expect(summary.contains("summaryMuscleCoverage"))
        let summaryCoverage = try source(
            "Cadence/Cadence/Features/Workout/WorkoutSummaryView+MuscleCoverage.swift")
        #expect(summaryCoverage.contains("MuscleCoverageDiagram"))
        #expect(summaryCoverage.contains("directSetsByMuscle"))
        #expect(summaryCoverage.contains("summary.muscleCoverage"))
        let active = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        #expect(active.contains("ExerciseMuscleCoverageMiniView"))
        let expansion = try source("Cadence/Cadence/Features/Shared/ExercisePhotoExpansionRow.swift")
        #expect(expansion.contains("ExerciseMuscleCoverageMiniView"))
        #expect(expansion.contains("muscleRoles"))

        let routes = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Routes.swift")
        #expect(routes.contains("RoutineDetailView("))
        #expect(routes.contains("openRoutineExercise"))
        #expect(routes.contains("copyRoutine"))
        #expect(routes.contains("startRoutinePlan"))
    }

    @Test func findHasNoDraftMiniPlayerOrDraftRoute() throws {
        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(!picker.contains("draftSummary"))
        #expect(!picker.contains("PlanningDraft"))
        #expect(!picker.contains("case draft"))
        let routes = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Routes.swift")
        #expect(!routes.contains("WorkoutDraftView"))
        #expect(!routes.contains("case draft"))
        let homeScroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(!homeScroll.contains("currentPlanningDraft"))
        #expect(!homeScroll.contains("home.continueDraft"))
        let homeModel = try source("Cadence/Cadence/Features/Home/HomeView+DashboardModel.swift")
        #expect(!homeModel.contains("planningDrafts"))
    }

    @Test func editorCreatesANewRoutineThroughTheFactoryAndStore() throws {
        let editor = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
            + "\n" + source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
            + "\n" + source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+SuggestExercise.swift")
        #expect(editor.contains("CustomRoutineFactory.makePlan"))
        #expect(editor.contains("CustomRoutineStore.create"))
        #expect(editor.contains("routineEditor.addExercise"))
        #expect(editor.contains("routineEditor.suggestExercise"))
        #expect(editor.contains("SuggestedExerciseRequestFactory.make"))
        #expect(editor.contains("style: .personalized"))
        #expect(editor.contains("alreadyAllocatedByMuscle: allocated"))
        #expect(editor.contains("sets: suggestion.plannedSets"))
        #expect(editor.contains("reps: suggestion.repRange.lowerBound"))
        #expect(!editor.contains("repLadder?.count ?? suggestion.plannedSets"))
        #expect(!editor.contains("repLadder?.last ?? suggestion.repRange.lowerBound"))
        #expect(editor.contains("routineEditor.repScheme"))
        #expect(editor.contains("WorkoutRepScheme.lastUsed(in: sessions)"))
        #expect(editor.contains("repLadder: activeLadder"))
        #expect(editor.contains("case copy(WorkoutPlan)"))
        #expect(!editor.contains("routine.update"))
        #expect(!editor.contains("context.delete"))
    }
}
