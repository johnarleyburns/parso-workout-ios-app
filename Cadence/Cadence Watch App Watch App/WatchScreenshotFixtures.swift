#if DEBUG
import Foundation
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Holds the real models and seeded rows each catalogue screen needs. Built
/// once per catalogue view and prepared on the main actor before the screen
/// announces readiness to the simulator capture script.
@MainActor
final class WatchScreenshotFixtures {
    let launch = WatchScreenshotData.launch
    var previewSetup: WatchStrengthPreviewSetup
    let yogaPlan = WatchScreenshotData.yogaPlan
    let storeBootstrap = WatchStoreBootstrap(catalogPlaceholder: true)
    let intervalSetupModel = IntervalSetupModel(kind: "hiit")

    var catalog: ExerciseCatalogSnapshot?
    var benchEntry: ExerciseCatalogEntry?
    var previousWorkout: WatchPreviousWorkout?
    var myWorkoutRow: WatchMyWorkoutRow?
    var historySummary: WatchWorkoutHistorySummary?
    var cardioMetrics: CardioMetricsModel?
    var cardioSummary: WatchWorkoutManager.SavedWorkoutSummary?
    var sessionSetRow: WatchSessionSetRow?

    var flowKeypad: WatchStrengthFlowModel?
    var flowRest: WatchStrengthFlowModel?
    var flowHome: WatchStrengthFlowModel?
    var flowPartners: WatchStrengthFlowModel?
    var flowWarmup: WatchStrengthFlowModel?
    var flowCooldown: WatchStrengthFlowModel?
    var flowSummary: WatchStrengthFlowModel?
    var flowReview: WatchStrengthFlowModel?
    var flowAdd: WatchStrengthFlowModel?
    var flowSuggested: WatchStrengthFlowModel?

    init() {
        previewSetup = WatchStrengthPreviewSetup(launch: WatchScreenshotData.launch)
    }

    func prepare(screen: WatchScreenshotScreen, context: ModelContext,
                 settings: AppSettings) async {
        switch screen {
        case .watchSetKeypadView, .watchStrengthControlsPage:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                flow.startLogSet(for: first)
            }
            flowKeypad = flow
        case .watchRestView:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 1)
            }
            flowRest = flow
        case .watchStrengthHomeView, .watchTodaySetsView, .watchEditSavedSetView, .watchUndoSetView:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 1)
            }
            if case .rest = flow.stage {
                flow.restTimer.skip()
                flow.finishRest()
            }
            flowHome = flow
            if case .watchEditSavedSetView = screen { sessionSetRow = flow.sessionSetRows().first }
            if case .watchUndoSetView = screen { sessionSetRow = flow.sessionSetRows().first }
        case .watchPartnersView:
            let flow = makeFlow(context: context, settings: settings, partners: ["Alex", "Sam"])
            flow.goToPartners()
            flowPartners = flow
        case .watchWarmUpView:
            let flow = makeFlow(context: context, settings: settings, warmupMinutes: 2)
            _ = flow.beginWarmup()
            flowWarmup = flow
        case .watchCoolDownView:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 1)
            }
            flow.finish()
            flowCooldown = flow
        case .watchStrengthSummaryView:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 3)
            }
            flow.recordHeartRate(WatchScreenshotData.hrSamples(duration: 420, base: 124))
            flow.finish()
            if case .cooldown = flow.stage { flow.skipCooldown() }
            flowSummary = flow
        case .watchStrengthReviewView:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 2)
            }
            flowReview = flow
        case .watchAddExerciseView:
            flowAdd = makeFlow(context: context, settings: settings)
        case .watchSuggestedExerciseView, .watchAddExercisePreview:
            if catalog == nil {
                catalog = await ExerciseCatalogSnapshot.load(from: context.container, recentLimit: 0)
            }
            if case .watchAddExercisePreview = screen {
                benchEntry = catalog?.entries.first { $0.name == "Bench Press" }
            }
            if case .watchSuggestedExerciseView = screen {
                flowSuggested = makeFlow(context: context, settings: settings)
            }
        case .watchPreviousDetailView:
            previousWorkout = WatchLiftSources.load(from: context).last
        case .watchHistoricalWorkoutSummaryView, .watchCompletedRouteView:
            historySummary = WatchScreenshotData.strengthHistorySummary(
                profile: settings.resolvedCardioIntensityProfile)
        case .watchCardioView, .watchCardioSummaryView:
            cardioMetrics = WatchScreenshotData.cardioMetrics(settings: settings)
            if case .watchCardioSummaryView = screen {
                cardioSummary = WatchScreenshotData.cardioSavedSummary()
            }
        case .watchMyWorkoutDestination, .watchCompletedRouteView:
            let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
            if let seeded = sessions
                .filter({ $0.endedAt != nil && $0.deletedAt == nil && $0.completedOwnerWorkingSetCount > 0 })
                .sorted(by: { $0.date < $1.date })
                .first {
                let input = WatchMyWorkouts.HistoryInput(
                    id: seeded.id, title: seeded.title, date: seeded.date,
                    setCount: seeded.completedOwnerWorkingSetCount)
                myWorkoutRow = WatchMyWorkouts.rows(plan: nil, history: [input]).first
            }
        case .watchExerciseBrowseView:
            if catalog == nil {
                catalog = await ExerciseCatalogSnapshot.load(from: context.container, recentLimit: 0)
            }
        default:
            break
        }
    }

    private func makeFlow(context: ModelContext, settings: AppSettings,
                          partners: [String] = [], warmupMinutes: Int = 0) -> WatchStrengthFlowModel {
        let model = WatchStrengthFlowModel(
            context: context,
            unit: settings.unit,
            cooldownDefault: 5,
            restDefault: 60,
            warmupDefault: warmupMinutes,
            setDefaultHistory: nil,
            defaultRepScheme: WatchScreenshotData.repLadder)
        model.start(title: "Upper Strength",
                    plannedExerciseNames: WatchScreenshotData.strengthExercises,
                    repLadder: WatchScreenshotData.repLadder,
                    initialPartnerNames: partners,
                    createSession: true)
        return model
    }

    private func log(_ model: WatchStrengthFlowModel, exercise: Exercise,
                     sets: Int, weight: Double = 80, reps: Double = 8) {
        for _ in 0..<sets {
            model.startLogSet(for: exercise)
            model.currentWeight = weight
            model.currentReps = reps
            _ = model.logSet()
        }
    }
}
#endif
