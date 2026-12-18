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
    var flowShared: WatchStrengthFlowModel?
    var flowStrengthHome: WatchStrengthFlowModel?
    var flowPartners: WatchStrengthFlowModel?
    var flowWarmup: WatchStrengthFlowModel?
    var flowCooldown: WatchStrengthFlowModel?
    var flowSummary: WatchStrengthFlowModel?
    var flowReview: WatchStrengthFlowModel?
    var flowAdd: WatchStrengthFlowModel?
    var flowSuggested: WatchStrengthFlowModel?

    init() {
        var setup = WatchStrengthPreviewSetup(launch: WatchScreenshotData.launch)
        setup.partnerNames = ["Alex"]
        previewSetup = setup
    }

    func prepare(screen: WatchScreenshotScreen, context: ModelContext,
                 settings: AppSettings) async {
        if settings.userAge == nil { settings.userAge = 40 }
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
                log(flow, exercise: first, sets: 1, weight: 83.91, reps: 9, rpe: 8)
            }
            flowRest = flow
        case .watchStrengthHomeView:
            flowStrengthHome = makeFlow(context: context, settings: settings)
        case .watchTodaySetsSharedView:
            let flow = makeFlow(context: context, settings: settings, partners: ["Alex"])
            if let first = flow.exerciseList.first?.exercise {
                flow.startLogSet(for: first)
                flow.currentWeight = 83.91
                flow.currentReps = 9
                flow.effortValue = 8.0
                _ = flow.logSet()
                flow.selectPerformer(at: 1)
                flow.startLogSet(for: first)
                flow.currentWeight = 52.16
                flow.currentReps = 8
                flow.effortValue = 8.0
                _ = flow.logSet()
            }
            if case .rest = flow.stage {
                flow.restTimer.skip()
                flow.finishRest()
            }
            flowShared = flow
        case .watchTodaySetsView, .watchEditSavedSetView, .watchUndoSetView, .watchWorkoutMusclesView:
            let flow = makeFlow(context: context, settings: settings)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 1, weight: 83.91, reps: 9, rpe: 8)
                log(flow, exercise: first, sets: 1, weight: 86.18, reps: 7, rpe: 9)
            }
            if case .rest = flow.stage {
                flow.restTimer.skip()
                flow.finishRest()
            }
            flowHome = flow
            if case .watchEditSavedSetView = screen { sessionSetRow = flow.sessionSetRows().last }
            if case .watchUndoSetView = screen { sessionSetRow = flow.sessionSetRows().last }
        case .watchPartnersView, .watchPartnersManualSwitchView:
            let flow = makeFlow(context: context, settings: settings, partners: ["Alex"])
            flow.goToPartners()
            if case .watchPartnersManualSwitchView = screen { flow.selectPerformer(at: 1) }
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
            flow.session?.date = Date().addingTimeInterval(-1574)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 9, weight: 83.91, reps: 8, rpe: 8)
            }
            flow.recordHeartRate(WatchScreenshotData.hrSamples(duration: 1574, base: 126))
            flow.finish()
            if case .cooldown = flow.stage { flow.skipCooldown() }
            flowSummary = flow
        case .watchStrengthReviewView:
            let flow = makeFlow(context: context, settings: settings)
            flow.session?.date = Date().addingTimeInterval(-1574)
            if let first = flow.exerciseList.first?.exercise {
                log(flow, exercise: first, sets: 9, weight: 83.91, reps: 8, rpe: 8)
            }
            if case .rest = flow.stage {
                flow.restTimer.skip()
                flow.finishRest()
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
            previousWorkout = WatchLiftSources.load(from: context).first
        case .watchHistoricalWorkoutSummaryView:
            historySummary = WatchScreenshotData.strengthHistorySummary(
                profile: settings.resolvedCardioIntensityProfile)
        case .watchCompletedRouteView:
            myWorkoutRow = WatchScreenshotData.cardioRow
            historySummary = WatchScreenshotData.cardioHistorySummary(
                profile: settings.resolvedCardioIntensityProfile)
        case .watchCardioView, .watchCardioSummaryView,
             .watchCardioLiveOverviewView, .watchCardioLivePerformanceView,
             .watchCardioLiveTimeView, .watchCardioLiveLapsView,
             .watchCardioLiveHeartView, .watchCardioLiveTargetView:
            cardioMetrics = WatchScreenshotData.cardioMetrics(settings: settings)
            if case .watchCardioSummaryView = screen {
                cardioSummary = WatchScreenshotData.cardioSavedSummary()
                cardioMetrics?.elapsed = 1800
                cardioMetrics?.distanceMeters = 5100
                cardioMetrics?.currentPaceSecPerKm = 353
                cardioMetrics?.hrBPM = 142
            }
        case .watchMyWorkoutDestination:
            myWorkoutRow = WatchScreenshotData.cardioRow
        case .watchSettingsView:
            settings.spokenCues = true
        case .watchExerciseNoteView:
            WatchExerciseNoteStore.save(note: "Seat position 4",
                                        cue: "at the chest", for: "Bench Press")
        case .watchExerciseProgressView:
            await seedExerciseProgress(context: context)
        case .watchExerciseBrowseView:
            if catalog == nil {
                catalog = await ExerciseCatalogSnapshot.load(from: context.container, recentLimit: 0)
            }
        default:
            break
        }
    }

    private func seedExerciseProgress(context: ModelContext) async {
        let container = context.container
        let now = Date()
        await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            let exercises = (try? bg.fetch(FetchDescriptor<Exercise>())) ?? []
            guard let bench = exercises.first(where: {
                $0.name.caseInsensitiveCompare("Bench Press") == .orderedSame
            }) else { return }
            let existing = (try? bg.fetch(FetchDescriptor<WorkoutSession>())) ?? []
            let samples: [(String, Int, Double)] = [
                ("Progress 190", 1, 86.18),
                ("Progress 180", 8, 81.65),
                ("Progress 175", 15, 79.38),
            ]
            for sample in samples where !existing.contains(where: { $0.title == sample.0 }) {
                let date = Calendar.current.startOfDay(
                    for: now.addingTimeInterval(-Double(sample.1) * 86_400)).addingTimeInterval(18 * 3600)
                if let session = try? WorkoutRepository.createSession(title: sample.0, date: date, in: bg) {
                    _ = try? WorkoutRepository.addSet(to: session, exercise: bench,
                                                      weightKg: sample.2, reps: 5,
                                                      rpe: 8, in: bg)
                    session.endedAt = date.addingTimeInterval(20 * 60)
                    session.isLogged = true
                }
            }
            try? bg.save()
        }.value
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
        model.session?.date = Date().addingTimeInterval(-60 * 86_400)
        return model
    }

    private func log(_ model: WatchStrengthFlowModel, exercise: Exercise,
                     sets: Int, weight: Double = 80, reps: Double = 8, rpe: Double? = 8) {
        for _ in 0..<sets {
            model.startLogSet(for: exercise)
            model.currentWeight = weight
            model.currentReps = reps
            model.effortMode = .rpe
            model.effortValue = rpe
            _ = model.logSet()
        }
    }
}
#endif
