import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import os
import UIKit
import CadencePhoneFeatures
/// Home dashboard.
struct HomeView: View {
    enum Surface: Equatable {
        case today
        case strength
        case cardio
        var title: String {
            switch self {
            case .today: return String(localized: "Today")
            case .strength: return String(localized: "Strength this week")
            case .cardio: return String(localized: "Cardio this week")
            }
        }
    }
    let surface: Surface
    init(surface: Surface = .today, navigationPath: Binding<NavigationPath>? = nil) {
        self.surface = surface
        self.externalPath = navigationPath
        self.usesExternalNavigation = navigationPath != nil
    }

    private static let performanceLog = OSLog(subsystem: "guru.parso.cladiron", category: "HomePerformance")
    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @Environment(ActiveWorkoutModel.self) var active
    @Environment(ContributionCoordinator.self) var contributions
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.openURL) var openURL
    @Environment(\.rootTabSelection) var rootTabSelection
    @Environment(WarmupCoverController.self) var warmupCover
    @Environment(WeekSurfacePresenter.self) var weekSurface: WeekSurfacePresenter?
    @Environment(\.cadenceModelContainer) var cadenceModelContainer
    /// Kept as lightweight placeholders for previews/tests; production reads
    /// publish value snapshots off-main instead of filling full history arrays.
    @State var sessions: [WorkoutSession] = []
    @State var resumableSessions: [WorkoutSession] = []
    @State var cardio: [CardioWorkout] = []
    @State var mindfulnessSessions: [MindfulnessSession] = []
    @State var homeHistorySnapshot = HomeHistorySnapshot.empty
    @State var homeHistorySnapshotGeneration = UUID()
    @State var assessments: [Assessment] = []
    @State var readinessEntries: [ReadinessEntry] = []
    @State var scheduledWorkouts: [ScheduledWorkout] = []
    @State var favoriteExercises: [Exercise] = []
    @AppStorage("home.dismissedObservationKeys.v1") var dismissedObservationKeysRaw = ""
    /// First-frame durable display restore phase; gates all history-derived Today work.
    @State var todayDisplayRestoreState: TodayDisplayRestoreState = .notStarted; @State var initialHealthLoadStarted = false
    @State var supporterThanksPresented = false
    @State var logPickerPresented = false
    @State var workoutControlsPresented = false
    @State var recoveryOptionsPresented = false
    @State private var ownedPath = NavigationPath()
    private let externalPath: Binding<NavigationPath>?
    let usesExternalNavigation: Bool
    /// Today owns its path; the dedicated Strength and Cardio roots supply one
    /// NavigationStack. Both cases carry only value routes.
    var pathBinding: Binding<NavigationPath> {
        externalPath ?? $ownedPath
    }
    var path: NavigationPath {
        get { pathBinding.wrappedValue }
        nonmutating set { pathBinding.wrappedValue = newValue }
    }
    @State var cardioType: CardioType?
    /// Quick Cardio is a picker-first flow; it also suppresses the live cardio
    /// presentation. Reset when the cardio presentation ends.
    @State var quickCardioFlow = false
    /// Pre-workout estimate used when the user starts cardio without HR.
    @State var pendingCardioEstimate: EstimatedCardioIntensity?
    /// True when a Quick Cardio setup screen follows the HR gate, so its
    /// completion launches directly instead of showing the HR gate twice.
    @State var cardioSetupAfterHR = false
    /// Explicit indoor/outdoor choice for distance-capable cardio. nil keeps
    /// the standalone recorder's legacy default for non-distance flows.
    @State var cardioTracksGPS: Bool?
    @State var outdoorType: CardioType?
    @State var otherCardioTitle: String?
    @State var intervalType: WorkoutType?
    @State var intervalLaunch: IntervalLaunch?
    @State var swimPresented = false; @State var swimEntry = SwimEntry.setup
    @State var pending: PendingWorkout?
    @State var hrGateKind: PendingWorkout.Kind?
    @State var startWarmupAfterHRGate = false
    /// Style chosen on the HR gate for indoor timer cardio.
    @State var pendingCardioMode: CardioTrainingMode = .steady
    @State var pendingCardioInterval = CardioIntervalSelection(storedID: nil)
    @State var today: DayActivity?
    @State var activityTrend: [DayActivity] = []
    @State var passiveSamples: [PassiveReadinessSample] = []
    @State var historyRefreshToken = UUID()
    @State var liveVolumeDelta: [MuscleGroup: Double] = [:]
    @State var timerCardioSetup: TimerCardioSetup?; @State var phoneRace: PhoneRaceSetup?
    @State var pendingPlan: EditablePlan?
    @State var captureHR = false
    @State var cardioPickerPresented = false
    @State var strengthDraftPresented = false
    @State var fillGapsPresented = false
    @State var cardioGoalFor: CardioType?
    @State var cardioRecommendation: CoachSession?; @State var pendingCardioWarmupMinutes = 0; @State var pendingCardioCooldownMinutes = 0; @State var pendingSwimAfterCardioStart = false
    @State var warnAddOn: (session: CoachSession, status: CoachAddOnStatus)?
    @State var outdoorGoalMeters: Double?
    @State var showAlternatives = false
    @State var showSupport = false
    @State var goalsPresented = false
@State var rescheduleTarget: OccurrenceRescheduleTarget?; @State var scheduledYogaLaunch: ScheduledYogaLaunch?; @State var yogaHomePresented = false; @State var yogaPreferredPlanID: String?
    @State var pendingAddGapsDeficits: [MuscleGroup: Double]?
    // Kept while Home's legacy readiness helpers remain available to routes
    // outside the Today dashboard; the check-in surface lives in Progress.
    @State var readinessPresented = false; @State var readinessExpanded = false
    @State var suggestedWorkoutCalculating = false
    @State var suggestedWorkoutFailure: String?
    @State var suggestedCardioCalculating = false
    @State var suggestedCardioFailure: String?
    /// Cancellable suggestion-generation handles and identity.
    @State var suggestedWorkoutTask: Task<Void, Never>?
    /// Rejects late results from invalidated suggestion snapshots.
    @State var suggestedWorkoutGeneration = SuggestionGenerationGate()
    @State var suggestedCardioTask: Task<Void, Never>?
    @State var suggestedCardio: CardioSuggestion?
    @State var todayCardioReviewPresented = false
    /// Today's "Suggested Cardio for You": cached first, newer one held pending.
    @State var todayCardio: CardioSuggestion?
    @State var pendingTodayCardio: CardioSuggestion?
    @State var todayCardioInput: CardioSuggestionInput?
    @State var todayCardioCalculating = false
    /// HIIT protocols skipped with "Suggest another" during this Cardio for You session.
    @State var lastSuggestedCardioInput: CardioSuggestionInput?
    @State var skippedHIITProtocolIDs: Set<String> = []
    /// Generated strength plan, shown as a sheet item after the chooser dismisses
    /// (avoids racing a value push against the nested Start Workout stack).
    @State var suggestedWorkoutPlan: EditablePlan?
    /// Reducer state for the dismissible Strength suggestion preview sheet.
    @State var suggestedStrengthPreview = SuggestedStrengthPreviewState(plan: nil)
    /// Value-only request behind the displayed Strength suggestion, reused for "Suggest another".
    @State var suggestedStrengthRequest: CoachSuggestionRequest?
    @State var suggestedStrengthAlternativeTask: Task<Void, Never>?
    @State var todaySuggestedPlan: EditablePlan?
    /// True only for the local, explicitly-labelled first-frame strength plan
    /// used while no durable Today record has reached this device yet.
    @State var todaySuggestionIsStartupFallback = false
    /// A freshly computed Today suggestion that differs from `todaySuggestedPlan`
    /// and awaits the user's explicit "show it". See `TodaySuggestionReplacementGate`.
    @State var pendingSuggestedWorkoutPlan: EditablePlan?
    /// Early key the rendered Today suggestion was produced under (nil = unproven).
    @State var todaySuggestionRenderedKey: String?
    /// Other Home entry points present directly too: a value push can lose its
    /// destination while the originating sheet dismisses (generic warning page).
    @State var workoutEditorPlan: EditablePlan?
    @State var quickLiftPresented = false  // Opens the routine page first.
    @State var strengthRoutinesPresented = false
    @State var pendingQuickLiftStart: QuickLiftStartRequest?
    @State var pendingStrengthStartEditable: EditablePlan?
    /// Holds a start request until the launching sheet finishes dismissing.
    @State var pendingSuggestedWorkoutRequest: SuggestedWorkoutRequest?
    @State var pendingSuggestedCardioInput: CardioSuggestionInput?
    @State var weeklyDetailSelection = WeeklyDetailSelection.persisted()
    @State var weeklyMuscleMapPanel: MuscleMapPanel = .front
    @State var weekScrollTarget: WeeklyDetailMode?
    @State var showWorkoutConflict = false
    @State var scheduledWorkoutBeingStarted: ScheduledWorkoutStartTarget?; @State var scheduleActionError: String?
    @State var routeFailure: HomeRouteFailure?
    #if DEBUG
    @State var routeDiagnostics: HomeRouteDiagnostics?
    #endif
    @State var confirmCancelPrevious = false
    @State var coachSnapshot: HomeCoachSnapshot = .placeholder
    @State var coachSnapshotSignatureUsed: HomeCoachModel.Signature?; @State var coachSnapshotReady = false; @State var coachInputsSettled = false  // settled: initial HealthKit ingest done
    @State var passiveSamplesLoaded = false; @State var homeActivityReady = false  // first weekly projection applied
    // Historical Home projections are cached separately from the coach snapshot.
    @State var strengthRequestState: TodayRequestCardState = .idle
    @State var cardioRequestState: TodayRequestCardState = .idle
    @State var cachedWorkoutsTodayRows: [WorkoutsTodayPresenter.Row] = []
    @State var cachedWeekStrengthEntries: [TodayActivityPresenter.Entry] = []; @State var cachedWeekCardioEntries: [TodayActivityPresenter.Entry] = []
    @State var cachedWeeklyVolumeKg = 0.0
    @State var cachedMuscleHistory: [HomeMuscleHistory] = []
    @State var cachedMuscleHistoryByPerformer: [String: [HomeMuscleHistory]] = [:]
    @State var cachedWeeklyVolumeByPerformer: [String: [MuscleGroup: Double]] = [:]
    @State var cachedWeeklyVolumeKgByPerformer: [String: Double] = [:]
    @State var cachedWeeklyVolumePerformers: [VolumeSummaryPerformer] = []
    @State var cachedScheduledItems: [PlannedWorkoutsPresenter.Item] = []
    @State var cachedRecentCardioTypes: [WorkoutType] = []
    @State var cachedTodayHeroActivity = TodayHeroActivitySnapshot.empty
    @State var cachedDashboard: HomeDashboardState?
    @State var cachedCompletedDayOffsets: Set<Int> = []; @State var dashboardRefreshTask: Task<Void, Never>?
    // Value-only weekly cardio/dose, published by the background projection.
    @State var cachedWeeklyCardio: WeeklyCardioSummary = .empty
    @State var cachedWeeklyActivityDose: WeeklyActivitySummary?
    @State var weeklyIntent: HomeWeeklyIntentSnapshot?
    @State var dashboardActivityReady = false
    @State var recommendationState = HomeRecommendationViewState()
    @State var homeCoachWeatherFetchState: HomeCoachWeatherFetchState = .idle
    @State var recommendationGenerationToken = UUID()
    @State var homeCoachWeatherCachedAt: Date?; @State var homeWeatherRetryToken = UUID(); @State var homeWeatherLastAttemptSlot: Int?; @State var homeWeatherHandledRetryToken: UUID?
    @State var homeCoachWeatherAuthorizationChecked = false
    @State var homeJustSavedWorkoutID: UUID?
    @State var homeJustSavedDayKey: String?
    @State var cachedTodayScheduledItems: [HomeTodayScheduledItem] = []; @State var cachedTodaySkippedItems: [HomeTodayScheduledItem] = []; @State var cachedCoachProjection: HomeCoachTodayProjection?; @State var cachedCoachHistoryKey: HomeCoachHistoryComputeKey?; @State var cachedCoachHistoryBase: HomeWeeklyCoachHistory?; @State var cachedCoachHasEligibleHistory = false

    func savePlatformSnapshot(for dashboard: HomeDashboardState) {
        let todayScheduled = scheduledWorkouts.first {
            Calendar.current.isDateInToday($0.scheduledDate) && $0.isVisible
        }
        let goal = settings.coachSchedulePreferences.weeklySetsPerMuscleGoal
        let targetedRows = dashboard.volume.filter(\.isTracked)
        let target = targetedRows.reduce(0.0) { total, _ in total + Double(goal) }
        model.updateWatchWeekSummary(WatchWeekSummaryPresenter.make(
            dashboard: dashboard, setsPerMuscleGoal: goal,
            cardioTargetMinutes: dashboard.cardioDetail.targetMinutes,
            yogaMinutes: weeklyIntent?.yogaMinutes ?? 0,
            yogaTargetMinutes: settings.coachSchedulePreferences.weeklyYogaTargetMinutes))
        CadencePlatformSnapshotStore.save(CadenceTodaySnapshot(
            dayKey: Self.dayString(),
            planTitle: todayScheduled?.title ?? String(localized: "Recovery day"),
            sessionTitles: todayScheduled.map { [$0.title] } ?? [],
            readinessLabel: todayReadiness.map { ReadinessCheckInPresenter.summary(for: $0) },
            estimatedMinutes: nil,
            setsCompleted: targetedRows.reduce(0) { $0 + $1.sets },
            setsTarget: target,
            cardioMinutes: dashboard.cardioDetail.moderateEquivalentMinutes,
            cardioTarget: dashboard.cardioDetail.targetMinutes,
            weeklyMuscles: dashboard.volume.map {
                CadenceWeeklyMuscleSnapshot(id: $0.displayName, sets: $0.sets,
                                            target: $0.isTracked ? Double(goal) : 0)
            },
            updatedAt: Date()))
    }
    /// Rebuilds and publishes the dashboard together so every refresh path
    /// (cold launch, coach refresh, activity/cardio refresh, live volume
    /// change) republishes the Watch weekly baseline the same way.
    func publishCachedDashboard() {
        let dashboard = makeDashboard()
        cachedDashboard = dashboard
        savePlatformSnapshot(for: dashboard)
    }
    var coachFacts: TrainingFacts { coachSnapshot.facts }
    var coachInsights: [Insight] { coachSnapshot.insights }
    var coachRecommendation: Recommendation { coachSnapshot.recommendation }
    var coachDecision: CoachDecision { coachSnapshot.decision }
    var coachPlan: WeeklyPlan { coachSnapshot.plan }
    var passiveReadinessDisplay: PassiveReadinessPresenter.Display? {
        PassiveReadinessPresenter.display(for: coachSnapshot.readiness)
    }
    var todayReadiness: ReadinessEntry? {
        let calendar = Calendar.current
        return readinessEntries.first(where: { calendar.isDateInToday($0.date) })
    }
    @State var testCardOverride: TestRecommendation?
    @State var testCardDismissed = false
    var testRecommendation: TestRecommendation? {
        if testCardDismissed { return nil }
        if let override = testCardOverride { return override }
        return HomeCoachModel.testRecommendation(
            coachHidden: settings.coachHidden,
            assessments: assessments,
            lastRecommendedAt: settings.lastTestRecommendationAt,
            snoozedUntil: settings.testRecommendationSnoozes)
    }
    /// Gates coach recomputation. Deliberately keyed on coarse history counts + the
    /// refresh token + coach-relevant settings — NOT per-set session churn — so
    /// logging a set never re-runs the pipeline. The token is bumped when a workout
    /// completes (and on log / ingest / delete / day-change); counts catch
    /// create/delete; settings catch preference edits. The signature type + rule
    /// now live in `HomeCoachModel` where they are unit-tested.
    var coachSignature: HomeCoachModel.Signature {
        HomeCoachModel.Signature(
            token: historyRefreshToken,
            sessionCount: homeHistorySnapshot.sessionCount,
            cardioCount: homeHistorySnapshot.cardioCount,
            assessmentCount: assessments.count,
            goal: settings.trainingGoal,
            experience: settings.experienceLevel,
            formula: settings.formula,
            schedule: settings.coachSchedulePreferences,
            profile: settings.coachPreferenceProfile,
            painToday: HomeCoachModel.painToday(readiness: readinessEntries),
            userAge: settings.userAge,
            cardioMaximumHROverride: settings.cardioMaximumHROverride,
            overrideWeekKey: settings.coachPlanOverrideWeekKey)
    }
    func buildCoachSnapshot() async -> HomeCoachSnapshot {
        let signpostID = OSSignpostID(log: Self.performanceLog)
        os_signpost(.begin, log: Self.performanceLog, name: "coachExtractionAndBuild", signpostID: signpostID)
        defer { os_signpost(.end, log: Self.performanceLog, name: "coachExtractionAndBuild", signpostID: signpostID) }
        let policy: PlanningConstraintPolicy = settings.isPlanOverrideActive() ? .meetDeficits : .safe
        let computed: CoachSnapshot
        if let cadenceModelContainer {
            computed = await HomeCoachModel.snapshotAsync(
                container: cadenceModelContainer,
                goal: settings.trainingGoal,
                experience: settings.experienceLevel,
                formula: settings.formula,
                schedule: settings.coachSchedulePreferences,
                profile: settings.coachPreferenceProfile,
                passiveSamples: passiveSamples,
                userAge: settings.userAge,
                cardioMaximumHROverride: settings.cardioMaximumHROverride,
                constraintPolicy: policy)
        } else {
            computed = await HomeCoachModel.snapshotAsync(
                sessions: sessions,
                cardio: cardio,
                assessments: assessments,
                readiness: readinessEntries,
                goal: settings.trainingGoal,
                experience: settings.experienceLevel,
                formula: settings.formula,
                schedule: settings.coachSchedulePreferences,
                profile: settings.coachPreferenceProfile,
                passiveSamples: passiveSamples,
                userAge: settings.userAge,
                cardioMaximumHROverride: settings.cardioMaximumHROverride,
                constraintPolicy: policy)
        }
        let snapshot = HomeCoachSnapshot(computed)

        // No hidden weekly plan is rebuilt here. The Watch Today hero mirrors the
        // phone's advisory suggestion; the Watch still lets the user start anything.
        model.updateWatchTodayPlan(watchTodayPlan(from: snapshot.decision, suggestedStrength: todaySuggestedPlan))
        let todayScheduled = PlannedWorkoutsPresenter.today(
            scheduledWorkouts.map(HomePlannedWorkoutsSection.item))
        CadencePlatformSnapshotStore.save(CadenceTodaySnapshot(
            dayKey: Self.dayString(),
            planTitle: String(localized: "Planned Workouts"),
            sessionTitles: todayScheduled.map(\.title),
            readinessLabel: todayReadiness.map { ReadinessCheckInPresenter.summary(for: $0) },
            updatedAt: Date()))
        return snapshot
    }

    func refreshCoachSnapshot() async {
        model.coachRefreshInProgress = true
        defer { model.coachRefreshInProgress = false }
        coachSnapshot = await buildCoachSnapshot()
        coachSnapshotReady = true
        liveVolumeDelta = [:]
        publishCachedDashboard()
    }
    @ViewBuilder
    var testRecommendationCard: some View {
        if let rec = testRecommendation {
            CoachTestRecommendationCard(
                recommendation: rec,
                onStart: { kind in
                    settings.lastTestRecommendationAt = Date()
                    testCardDismissed = true
                    path.append(HomeRoute.runAssessment(kind))
                },
                onPickDifferent: { pickDifferentTest() },
                onSnooze: { kind in snoozeTest(kind) })
        }
    }
    func pickDifferentTest() {
        let summaries = AssessmentMath.summaries(from: assessments)
        let inputs = CoachTestRecommendationEngine.Inputs(
            summaries: summaries,
            lastRecommendedAt: nil,   // ignore the weekly gate while cycling
            snoozedUntil: settings.testRecommendationSnoozes)
        let candidates = CoachTestRecommendationEngine.candidates(inputs)
        guard let current = testRecommendation else {
            testCardOverride = candidates.first
            return
        }
        if let idx = candidates.firstIndex(where: { $0.kind == current.kind }),
           idx + 1 < candidates.count {
            testCardOverride = candidates[idx + 1]
        } else {
            testCardOverride = candidates.first { $0.kind != current.kind } ?? current
        }
    }
    func snoozeTest(_ kind: AssessmentKind) {
        let until = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
        var snoozes = settings.testRecommendationSnoozes
        snoozes[kind.rawValue] = until
        settings.testRecommendationSnoozes = snoozes
        settings.lastTestRecommendationAt = Date()
        testCardOverride = nil
        testCardDismissed = true
    }
    var addOnRecommendation: CoachAddOnRecommendation { coachSnapshot.addOn }
    /// Resume card source: in-memory active session, or a persisted `isResumable`
    /// candidate that ActiveWorkoutModel hasn't yet adopted.
    var resumeSession: WorkoutSession? {
        active.strengthSession ?? resumableSessions.first(where: \.isResumable)
    }
    var todayStrength: (hasStrength: Bool, exerciseNames: [String]) { TodayLogHelper.completedStrength(sessions: sessions) }
    var weeklyVolumeKg: Double { cachedWeeklyVolumeKg }
}
