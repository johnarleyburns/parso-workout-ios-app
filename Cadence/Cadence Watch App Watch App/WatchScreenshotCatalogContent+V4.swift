#if DEBUG
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchScreenshotCatalogContent {
    @ViewBuilder
    func routeV4() -> some View {
        switch screen {
        // MARK: Routines and history
        case .watchRoutinesLibraryView:
            NavigationStack { WatchRoutinesLibraryView() }
        case .watchRoutineOverviewView:
            if let routine = WatchStrengthRoutines.builtIn(
                plans: [WatchScreenshotData.routineUpperStrength]).first {
                NavigationStack { WatchRoutineOverviewView(routine: routine) }
            } else {
                ProgressView()
            }
        case .watchStrengthRoutinesView:
            NavigationStack {
                WatchStrengthRoutinesView(
                    previewBuiltIn: WatchStrengthRoutines.builtIn(
                        plans: [WatchScreenshotData.routineUpperStrength,
                                WatchScreenshotData.routineFullBody]))
            }
        case .watchSavedRoutinesView:
            NavigationStack {
                WatchSavedRoutinesView(
                    previewStrength: [
                        WatchStrengthRoutines.custom(plan: WatchScreenshotData.routineUpperStrength,
                                                     id: UUID(uuidString: "00000000-0000-0000-0000-000000000108")!),
                        WatchStrengthRoutines.custom(plan: WatchScreenshotData.routineLegDay,
                                                     id: UUID(uuidString: "00000000-0000-0000-0000-000000000109")!),
                    ],
                    previewYoga: [fixtures.yogaPlan])
            }
        case .watchCompletedRouteView:
            if let row = fixtures.myWorkoutRow, let summary = fixtures.historySummary {
                NavigationStack { WatchCompletedRouteView(row: row, summary: summary) }
            } else {
                ProgressView()
            }
        case .watchWorkoutMusclesView:
            if let model = fixtures.flowHome {
                NavigationStack { WatchWorkoutMusclesView(model: model) }
            } else {
                ProgressView()
            }
        case .watchExerciseMusclesView:
            NavigationStack {
                WatchWorkoutMusclesView(exerciseNamed: "Bench Press", primary: [.chest],
                                        supporting: [.shoulders, .triceps],
                                        showsSupportingNames: true)
            }
        case .watchMuscleGroupsBreakdownView:
            NavigationStack {
                WatchMuscleGroupsBreakdownView(
                    primary: [.chest, .lats, .biceps],
                    supporting: [.shoulders, .triceps, .middleBack])
            }
        case .watchExerciseNoteView:
            NavigationStack {
                WatchExerciseNoteView(exerciseName: "Bench Press",
                                      suggestedCue: "Pause briefly at the chest")
            }
        case .watchExerciseProgressView:
            NavigationStack { WatchExerciseProgressView(exerciseName: "Bench Press") }

        // MARK: Set screens
        case .watchSetOptionsView:
            NavigationStack {
                WatchSetOptionsView(effortText: "RPE 8", setTypeTitle: "Working",
                                    onEffort: {}, onSetType: {}, onExerciseInfo: {})
            }
        case .watchSetTypeView:
            NavigationStack {
                WatchSetTypeView(selected: .working) { _ in }
            }
        case .watchTodaySetsView:
            if let model = fixtures.flowHome {
                NavigationStack { WatchTodaySetsView(model: model) }
            } else {
                ProgressView()
            }
        case .watchTodaySetsSharedView:
            if let model = fixtures.flowShared {
                NavigationStack { WatchTodaySetsView(model: model) }
            } else {
                ProgressView()
            }
        case .watchSetsFilterView:
            NavigationStack {
                WatchSetsFilterView(selection: .constant(nil), performers: ["Me", "Alex"])
            }
        case .watchTodaySetsEmptyView:
            if let model = fixtures.flowKeypad {
                NavigationStack { WatchTodaySetsView(model: model) }
            } else {
                ProgressView()
            }
        case .watchEditSavedSetView:
            if let model = fixtures.flowHome, let row = fixtures.sessionSetRow {
                NavigationStack { WatchEditSavedSetView(model: model, row: row) }
            } else {
                ProgressView()
            }
        case .watchUndoSetView:
            if let model = fixtures.flowHome, let row = fixtures.sessionSetRow {
                NavigationStack {
                    WatchUndoSetView(model: model, row: row, onFinish: {})
                }
            } else {
                ProgressView()
            }
        case .watchSetNotSavedView:
            WatchSetNotSavedView(
                draft: WatchSetNotSavedDraft(exerciseName: "Bench Press",
                                             loadText: "185 lb", reps: 9),
                isRetrying: false, onRetry: {}, onBack: {})
        case .watchAddExerciseMenuView:
            NavigationStack {
                WatchAddExerciseMenuView(
                    existingNames: WatchScreenshotData.strengthExercises,
                    onFind: {}, onCoach: {},
                    onCreateCustom: { name, _ in .added(name: name) },
                    onBack: {})
            }
        case .watchAddExerciseNoResultsView:
            NavigationStack {
                WatchAddExercisePicker(
                    initialQuery: "Cable fly",
                    initialFilter: WatchExerciseFilter(equipment: .barbell),
                    existingNames: [],
                    activeWorkingSets: [],
                    onAddCatalog: { entry in .added(name: entry.name) },
                    onAddSuggested: { exercise, _ in .added(name: exercise.name) },
                    onCreateCustom: { name, _ in .added(name: name) },
                    onBack: {},
                    onAdded: {})
            }
        case .watchWorkoutViewsView:
            NavigationStack { WatchWorkoutViewsView(kind: .run) }
        case .watchExerciseBrowseView:
            NavigationStack {
                WatchExerciseBrowseView(catalog: fixtures.catalog ?? .empty) { _ in }
            }
        case .watchExerciseFilterView:
            NavigationStack {
                List {
                    WatchExerciseFilterSection(
                        filter: .constant(WatchExerciseFilter(equipment: .barbell)),
                        entries: [])
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(WatchTone.canvas.ignoresSafeArea())
                .watchScreenTitle("Equipment")
            }
        case .watchHealthAccessView:
            NavigationStack { WatchHealthAccessView() }

        // MARK: Yoga
        case .watchYogaPoseBrowserView:
            NavigationStack {
                WatchYogaPoseBrowserView(poses: fixtures.yogaPlan.steps.map(\.pose))
            }
        case .watchYogaPoseGuideView:
            NavigationStack {
                WatchYogaPoseGuideView(pose: fixtures.yogaPlan.steps[0].pose)
            }
        case .watchYogaPoseGuideDownDogView:
            NavigationStack {
                WatchYogaPoseGuideView(pose: fixtures.yogaPlan.steps[1].pose)
            }
        case .watchYogaPoseGuidePausedView:
            NavigationStack {
                WatchYogaPoseGuideView(pose: fixtures.yogaPlan.steps[1].pose,
                                       pausedRemaining: 38, onResume: {})
            }

        // MARK: Cardio screens and faces
        case .watchCardioSetupSteadyView:
            NavigationStack {
                WatchCardioSetupView(kind: .run, location: $cardioLocation,
                                     lapLength: $cardioLapLength, unit: settings.unit,
                                     plannedDurationSeconds: 1800, targetZone: 3,
                                     initialStage: .setup, onStart: { _ in })
            }
        case .watchCardioSetupProtocolsView:
            NavigationStack {
                WatchCardioSetupView(kind: .run, location: $cardioLocation,
                                     lapLength: $cardioLapLength, unit: settings.unit,
                                     plannedDurationSeconds: 1800, targetZone: 3,
                                     initialStage: .protocols, initialProtocolID: "tabata",
                                     onStart: { _ in })
            }
        case .watchCardioSetupIntervalReviewView:
            NavigationStack {
                WatchCardioSetupView(kind: .run, location: $cardioLocation,
                                     lapLength: $cardioLapLength, unit: settings.unit,
                                     plannedDurationSeconds: 1800, targetZone: 3,
                                     initialStage: .intervalReview, initialProtocolID: "tabata",
                                     onStart: { _ in })
            }
        case .watchCardioStartingView:
            NavigationStack {
                WatchCardioStartingView(sport: "Run", mode: "Steady state")
            }
        case .watchCardioLiveOverviewView:
            if let metrics = fixtures.cardioMetrics {
                WatchCardioView(metrics: metrics, kind: .run, spec: WatchScreenshotData.cardioSpec,
                                initialFace: .overview)
            } else {
                ProgressView()
            }
        case .watchCardioLivePerformanceView:
            if let metrics = fixtures.cardioMetrics {
                WatchCardioView(metrics: metrics, kind: .run, spec: WatchScreenshotData.cardioSpec,
                                initialFace: .performance)
            } else {
                ProgressView()
            }
        case .watchCardioLiveTimeView:
            if let metrics = fixtures.cardioMetrics {
                WatchCardioView(metrics: metrics, kind: .run, spec: WatchScreenshotData.cardioSpec,
                                initialFace: .time)
            } else {
                ProgressView()
            }
        case .watchCardioLiveLapsView:
            let metrics = WatchScreenshotData.cardioLapsMetrics(settings: settings)
            WatchCardioView(metrics: metrics, kind: .run, spec: WatchScreenshotData.cardioSpec,
                            initialFace: .laps)
        case .watchCardioLiveHeartView:
            if let metrics = fixtures.cardioMetrics {
                WatchCardioView(metrics: metrics, kind: .run, spec: WatchScreenshotData.cardioSpec,
                                initialFace: .heart)
                    .onAppear { manager.currentBPM = 142 }
            } else {
                ProgressView()
            }
        case .watchCardioLiveTargetView:
            if let metrics = fixtures.cardioMetrics {
                WatchCardioView(metrics: metrics, kind: .run, spec: WatchScreenshotData.cardioSpec,
                                initialFace: .target)
            } else {
                ProgressView()
            }
        case .watchCardioLiveSwimView:
            WatchCardioView(
                metrics: WatchScreenshotData.cardioSwimMetrics(settings: settings),
                kind: .swim,
                spec: WorkoutConfigurationSpec(kind: .swim, location: .pool(lapLength: 25),
                                               heartRateEnabled: true,
                                               plannedDurationSeconds: 1800, targetZone: 2),
                initialFace: .overview)
        case .watchBoxingSetupScreen:
            NavigationStack { WatchBoxingSetupScreen { _ in } }
        default:
            EmptyView()
        }
    }
}
#endif
