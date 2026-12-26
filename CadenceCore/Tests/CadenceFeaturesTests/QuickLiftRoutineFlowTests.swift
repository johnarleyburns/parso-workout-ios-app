import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures

/// Structural contracts for the routine-selection and builder flow. Rendered
/// behavior is covered by the PR's device checklist because this repository
/// has no UI test target.
struct QuickLiftRoutineFlowTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func quickLiftPutsCustomRoutinesBeforeTheBuiltInLibrary() throws {
        let picker = try source("Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift")
            + "\n" + (try source("Cadence/Cadence/Features/Train/QuickLiftRoutineBuilderView.swift"))
        let custom = try #require(picker.range(of: "customSection"))
        let library = try #require(picker.range(of: "WorkoutRoutineCatalog.sections"))
        #expect(custom.lowerBound < library.lowerBound)
        #expect(picker.contains("Select a routine below to begin."))
        #expect(!picker.contains("Empty Routine"), "Create routine already starts from an empty one")
        #expect(picker.contains("Repeat Workout"))
        #expect(picker.contains("PreviousWorkoutsView(onEditorStart: onStartEditable)"))
        #expect(picker.contains("Create My Own Routine"))
        #expect(picker.contains("Start from an empty routine"))
        #expect(picker.contains("Start from a copy"))
        #expect(picker.contains("CustomRoutineEditorView(mode: presentation.mode)"))
        #expect(picker.contains(".swipeActions"))
        #expect(picker.contains("CustomRoutineStore.softDelete"))
        #expect(picker.contains("CustomRoutineStore.restore"))
    }

    @Test func routineDetailShowsTheFullPageAndOnlyEditsCustomRoutines() throws {
        let detail = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
            + (try source("Cadence/Cadence/Features/Library/RoutineDetailView+DetailSections.swift"))
        #expect(detail.contains("routine.description.toggle"))
        #expect(detail.contains("Show more…"))
        #expect(detail.contains("Show less"))
        #expect(detail.contains("CoachSourcesLink"))
        #expect(detail.contains("Format.prescription"))
        #expect(detail.contains("targetSets"),
                "each exercise row must show the prescribed sets as well as reps")
        #expect(!detail.contains("ExercisePhotoExpansionRow"))
        #expect(detail.contains("routine.exercise.toggle."))
        #expect(detail.contains("routine.exercise.showDetails."))
        #expect(detail.contains("routine.exercise.note."))
        #expect(detail.contains("if let onEdit"))
        #expect(detail.contains("routine.edit"))
        #expect(!detail.contains("routine.exercise.info."))
        #expect(detail.contains("openExerciseInfo"))
        #expect(detail.contains("RoutineExerciseInfoSheet"))
        #expect(detail.contains("RepSchemePicker(plan: plan, onStart: onStart)"))
        #expect(!detail.contains("CustomRoutineStore"))
        #expect(!detail.contains("context.delete"))
    }

    @Test func builderSavesOrStartsWithoutADestructiveDelete() throws {
        let editor = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
            + "\n" + source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
        #expect(editor.contains("case edit(routineID: UUID, plan: WorkoutPlan)"))
        #expect(editor.contains("CustomRoutineStore.update"))
        #expect(editor.contains("CustomRoutineStore.create"))
        #expect(editor.contains("routineEditor.save"))
        #expect(editor.contains("routineEditor.start"))
        #expect(editor.contains("onStart(plan)"))
        #expect(!editor.contains("context.delete"))
        #expect(!editor.contains("context.delete(row)"))
    }

    @Test func yogaHomePutsCustomRoutinesFirstAndOffersTheBuilder() throws {
        let home = try source("Cadence/Cadence/Features/Yoga/YogaHomeView.swift")
        let custom = try #require(home.range(of: "customRoutinesSection(catalog)"))
        let builtIn = try #require(home.range(of: "routinesSection(catalog)"))
        #expect(custom.lowerBound < builtIn.lowerBound)
        #expect(home.contains("My routines"))
        #expect(home.contains("Create routine"))
        #expect(home.contains("YogaRoutineBuilderStartChoiceView"))
        #expect(home.contains("CustomYogaRoutineStore.softDelete"))
        #expect(home.contains("CustomYogaRoutineStore.restore"))
        #expect(home.contains(".swipeActions"))
    }

    @Test func yogaBuilderSupportsEmptyCopySaveAndStart() throws {
        let views = try source("Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift")
        let builder = try source("Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift")
        let picker = try source("Cadence/Cadence/Features/Yoga/YogaPosePickerView.swift")
        #expect(views.contains("case new"))
        #expect(views.contains("case copy(YogaRoutinePlan)"))
        #expect(views.contains("case edit(routineID: UUID, payload: CustomYogaRoutinePayload)"))
        #expect(builder.contains("yogaBuilder.save"))
        #expect(builder.contains("yogaBuilder.start"))
        #expect(picker.contains("YogaPosePickerView"))
        #expect(builder.contains("CustomYogaRoutineStore.create"))
        #expect(builder.contains("CustomYogaRoutineStore.update"))
        #expect(builder.contains("YogaRoutinePlayerView"))
        #expect(!builder.contains("context.delete"))
    }

    #if canImport(SwiftData)
    @Test func customYogaRoutinesAreExportedAndInTheStoreSchema() {
        #expect(ExportNativeDatabase.entityNames.contains("CustomYogaRoutine"))
        #expect(CadenceStore.schema.entities.contains { $0.name == "CustomYogaRoutine" })
        #expect(CadenceStore.syncSchema.entities.contains { $0.name == "CustomYogaRoutine" })
    }
    #endif
}
