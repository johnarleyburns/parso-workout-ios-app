#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension PhoneScreenshotCatalogContent {
    @ViewBuilder
    var trainScreens: some View {
        switch screen {
        case .sessionView:
            if let session = fixtures.liveSession(in: context) ?? fixtures.sampleSession(in: context) {
                NavigationStack { SessionView(session: session) }
            } else {
                EmptyView()
            }
        case .workoutSummaryView:
            if let session = fixtures.sampleSession(in: context) {
                WorkoutSummaryView(data: .from(session: session), onDone: {})
            } else {
                EmptyView()
            }
        case .sessionInlineEditorSheet:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                SessionInlineEditorSheet(
                    config: fixtures.inlineEditorConfig(),
                    exercise: exercise,
                    wouldBePR: { _, _ in true },
                    onSave: { _ in },
                    onDelete: {},
                    onCancel: {},
                    onActivity: {},
                    onEffortMode: { _ in },
                    onAddPartner: {})
            } else {
                EmptyView()
            }
        case .inlineSetEditorView:
            InlineSetEditorView(
                config: fixtures.inlineEditorConfig(),
                wouldBePR: { _, _ in true },
                onSave: { _ in },
                onDelete: {},
                onCancel: {},
                onActivity: {},
                onEffortMode: { _ in },
                onAddPartner: nil)
        case .exercisePickerView:
            ExercisePickerView(action: .add, onPick: { _ in })
        case .exerciseSwapView:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                ExerciseSwapView(source: exercise, onPick: { _ in })
            } else {
                EmptyView()
            }
        case .findExercisesView:
            FindExercisesView()
        case .exerciseDetailView:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                NavigationStack { ExerciseDetailView(exercise: exercise, onPick: { _ in }) }
            } else {
                EmptyView()
            }
        case .templatesView:
            NavigationStack { TemplatesView() }
        case .templateEditorView:
            TemplateEditorView()
        case .customExerciseEditView:
            CustomExerciseEditView(initialName: "Cladiron Landmine Press", onSave: { _ in })
        case .customRoutineEditorView:
            CustomRoutineEditorView(mode: .copy(fixtures.builtInPlan), onStart: { _ in })
        case .customRoutineDetailView:
            if let id = fixtures.customRoutineID {
                NavigationStack {
                    CustomRoutineDetailView(routineID: id, onStart: { _, _ in })
                }
            } else {
                EmptyView()
            }
        case .routineDetailView:
            NavigationStack {
                RoutineDetailView(plan: fixtures.builtInPlan, onStart: { _, _ in }, onCopy: {})
            }
        case .routineInfoSheet:
            RoutineInfoSheet(info: fixtures.routineInfo)
        case .routineExerciseInfoSheet:
            RoutineExerciseInfoSheet(movement: "Bench Press")
        case .quickLiftRoutineView:
            QuickLiftRoutineView(onStart: { _, _ in })
        case .routineBuilderStartChoiceView:
            RoutineBuilderStartChoiceView(
                customRoutines: fixtures.customRoutines(in: context),
                onChoose: { _ in })
        case .logStrengthEntryView:
            NavigationStack { LogStrengthEntryView(onDone: {}) }
        case .previousWorkoutPicker:
            if let session = fixtures.sampleSession(in: context) {
                PreviousWorkoutPicker(excluding: session, onPick: { _ in })
            } else {
                EmptyView()
            }
        case .workoutOptionsSheet:
            WorkoutOptionsSheet(
                plan: fixtures.builtInPlan,
                isActive: true,
                healthSaved: false,
                hasSets: true,
                hasContexts: true,
                onSelect: { _ in })
        case .workoutRoutinePicker:
            WorkoutRoutinePicker(onPick: { _ in })
        case .liveWorkoutVolumeSummary:
            ScrollView {
                LiveWorkoutVolumeSummary(
                    state: fixtures.liveVolumeState,
                    expanded: .constant(true))
                    .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
        default:
            EmptyView()
        }
    }
}
#endif
