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
        case .strengthStartView:
            StrengthStartView(
                todayWorkout: StrengthStartTodayWorkout(
                    title: "Upper Strength",
                    detail: "3 exercises · 9 sets",
                    plan: fixtures.editablePlan,
                    scheduledRecordID: nil,
                    occurrenceDayKey: "2026-12-20"),
                onStartToday: { _ in },
                onStartPlan: { _, _ in },
                onStartEditable: { _ in })
        case .strengthSetCardSurface:
            strengthSetCardScreenshot
        case .strengthRestSurface:
            strengthRestScreenshot
        case .strengthOptionsSheet:
            StrengthOptionsSheet(
                exerciseName: "Bench Press",
                currentKind: .working,
                restSeconds: 90,
                healthSaved: false,
                hasSets: true,
                isPaused: false,
                showsEffort: true,
                heartRateValue: "Connect",
                onSelect: { _ in })
        case .strengthPlanSheet:
            let rows = [
                StrengthPlanRow(id: UUID(), name: "Bench Press", status: .done),
                StrengthPlanRow(id: UUID(), name: "Overhead Press",
                                status: .current(set: 2, total: 3)),
                StrengthPlanRow(id: UUID(), name: "Barbell Row", status: .planned(total: 3))
            ]
            StrengthPlanSheet(
                sessionTitle: "Upper Strength",
                elapsedSubtitle: "12:34 · 1 of 3 exercises done",
                rows: rows,
                exercisesByID: [:],
                hasWorkoutDetails: true,
                isEditing: .constant(false),
                onSelect: { _ in },
                onMove: { _, _ in },
                onRemoveRequest: { _ in },
                onAddExercise: {},
                onFinish: {},
                onClose: {},
                onVolumeSummary: {},
                onWorkoutDetails: {})
        case .strengthSetsSheet:
            StrengthSetsSheet(
                exercise: fixtures.exercise(named: "Bench Press", in: context),
                context: nil,
                unit: .kilograms,
                repScheme: [8, 8, 8],
                onRepSchemeChange: { _ in },
                onTapSet: { _ in },
                onAddSet: {},
                onSwap: {},
                onRemove: {},
                onBack: {},
                onContinue: {})
        case .strengthAddExerciseSheet:
            if let request = fixtures.suggestedExerciseRequest {
                StrengthAddExerciseSheet(
                    request: request,
                    recentNames: ["Deadlift", "Back Squat"],
                    exerciseForName: { name in
                        fixtures.exercise(named: name, in: context)
                    },
                    onAddSuggested: { _ in },
                    onAddExercise: { _ in },
                    onClose: {})
            } else {
                EmptyView()
            }
        case .strengthPlatesSheet:
            StrengthPlatesSheet(
                exerciseName: "Bench Press",
                unit: .kilograms,
                targetDisplayWeight: 60,
                barWeightKg: 20,
                profileID: "barbell",
                onApplyPlateMath: { _, _ in })
        case .strengthHowToSheet:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                StrengthHowToSheet(exercise: exercise, onDone: {})
            } else {
                EmptyView()
            }
        case .strengthKeypadSheet:
            StrengthKeypadSheet(
                exerciseName: "Bench Press",
                setNumber: 2,
                unit: .kilograms,
                initialMode: .weight,
                initialWeightText: "80",
                initialReps: 8,
                onApplyWeight: { _ in },
                onApplyReps: { _ in })
        case .strengthLastTimeSheet:
            let sets = (0..<3).map { index in
                SessionRenderModel.SetDisplay(
                    setID: UUID(),
                    weight: 80,
                    reps: index == 2 ? 7 : 8,
                    rpe: nil,
                    isWarmup: false,
                    usesBodyweight: false,
                    isOwnerSet: true,
                    performedBy: nil,
                    isAllTimePR: false)
            }
            StrengthLastTimeSheet(
                exerciseName: "Bench Press",
                sets: sets,
                unit: .kilograms,
                onUse: { _ in })
        case .strengthRemoveConfirmationSheet:
            StrengthRemoveConfirmationSheet(
                exerciseName: "Barbell Row",
                onRemove: {},
                onCancel: {})
        case .strengthFinishSheet:
            StrengthFinishSheet(
                onCoolDown: {},
                onFinish: {},
                onDelete: {},
                onCancel: {})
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

    private var strengthSetCardScreenshot: some View {
        let exercise = fixtures.exercise(named: "Bench Press", in: context)
        let draft = StrengthFocusDraft(
            exerciseID: exercise?.id ?? UUID(),
            editingSetID: nil,
            weight: 80,
            reps: 8,
            hasExplicitWeight: true,
            bodyweight: false,
            nonWeighted: false,
            performerID: nil,
            setNumber: 2,
            setTotal: 3,
            isBarbell: true,
            barWeightKg: 20,
            effort: nil,
            effortMode: .rir,
            unit: .kilograms)
        return VStack(spacing: 0) {
            StrengthSetCardSurface(
                exercise: exercise,
                draft: draft,
                plateCaption: "20 kg bar + 10 + 5 per side",
                showsLastTime: true,
                showsPlates: true,
                isEditing: false,
                isLarge: false,
                onTapHowTo: {},
                onDecreaseWeight: {},
                onIncreaseWeight: {},
                onTapWeight: {},
                onDecreaseReps: {},
                onIncreaseReps: {},
                onTapReps: {},
                onTapLastTime: {},
                onTapPlates: {})
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CadenceTheme.background.ignoresSafeArea())
    }

    private var strengthRestScreenshot: some View {
        let rest = RestTimerModel()
        rest.start(seconds: 90)
        let exercise = fixtures.exercise(named: "Bench Press", in: context)
        let state = LoggedSetRestState(
            setID: UUID(),
            exerciseID: exercise?.id ?? UUID(),
            exerciseName: "Bench Press",
            weightKg: 80,
            reps: 8,
            effortMode: .rir,
            nextSetNumber: 2,
            nextSetTotal: 3)
        return VStack(spacing: 0) {
            StrengthRestSurface(
                rest: rest,
                restState: state,
                nextExercise: exercise,
                nextSetText: "Set 2 · 80 × 8",
                showsEffort: true,
                effortMode: .rir,
                selectedRPE: nil,
                onAdd30: {},
                onSelectEffort: { _ in },
                onSelectEffortMode: { _ in },
                onOpenNextExercise: {},
                onAddExercise: {},
                onComplete: {},
                onChange: { _ in })
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CadenceTheme.background.ignoresSafeArea())
    }
}
#endif
