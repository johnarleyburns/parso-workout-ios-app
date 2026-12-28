#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension PhoneScreenshotCatalogContent {
    @ViewBuilder
    var rootScreens: some View {
        switch screen {
        case .rootTabView:
            RootTabView()
        case .weekSurfaceView:
            WeekSurfaceView(surface: .strength)
        case .adaptiveProgressRoot:
            AdaptiveProgressRoot()
        case .adaptiveSessionRoot:
            if let session = fixtures.liveSession(in: context) {
                AdaptiveSessionRoot(session: session)
            } else {
                MissingWorkoutRouteView()
            }
        case .warmupPhaseCover:
            WarmupPhaseCover(controller: fixtures.warmupController)
        case .guidedPhaseOverlay:
            GuidedPhaseOverlay(
                title: "Warm Up",
                minutes: 5,
                tint: .orange,
                idPrefix: "catalog-warmup",
                soundsEnabled: false,
                emphasis: .liveMetric,
                pauseShowsTitle: false,
                finishSystemImage: "chevron.forward.2",
                onFinish: { _ in },
                onSkip: { _ in },
                liveMetric: AnyView(GuidedPhaseLiveHRView(idPrefix: "catalog-warmup")))
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    var homeScreens: some View {
        switch screen {
        case .homeView:
            HomeView()
        case .thisWeekDetailView:
            NavigationStack {
                ThisWeekDetailView(
                    week: fixtures.weekDisplayFixture,
                    dashboard: fixtures.dashboardFixture,
                    muscleHistory: fixtures.muscleHistory.map { [$0] } ?? [],
                    isLoading: false,
                    unit: .kilograms,
                    setsPerMuscleGoal: 12,
                    onOpenMuscleBalance: {})
            }
        case .whyWorkoutView:
            NavigationStack {
                WhyWorkoutView(
                    presentation: fixtures.coachPresentationFixture,
                    rationale: SuggestedWorkoutRationale(
                        whyWorkout: "Back and chest are due.",
                        exercises: []),
                    workoutTitle: "Upper Body Strength",
                    onStart: {})
            }
        case .strengthView:
            StrengthView()
        case .cardioWeekView:
            CardioWeekView()
        case .homeMuscleDetailSheet:
            if let history = fixtures.muscleHistory {
                HomeMuscleDetailSheet(history: history, unit: .kilograms)
            } else {
                EmptyView()
            }
        case .homeConditionsRow:
            VStack {
                // One that fits at full size, one a step smaller, one temperature only.
                ForEach(["Partly cloudy", "Mostly clear and breezy",
                         "Scattered thunderstorms with strong gusts"], id: \.self) { condition in
                    HomeConditionsRow(
                        dateText: "Sun, Dec 27",
                        content: .weather(HomeCoachWeatherDisplay(
                            conditionText: condition, temperatureText: "72°F", symbolName: "cloud.sun.fill",
                            isUnsafe: false, hazardReason: nil)),
                        onEnable: {}, onOpenSettings: {}, onRetry: {})
                }
                Spacer()
            }
            .padding(CadenceTheme.pagePaddingCompact)
        case .homeRecommendationDetailSheet:
            HomeRecommendationDetailSheet(
                recommendation: fixtures.homeRecommendation,
                timeText: "45 min · 3 exercises")
        case .recommendationRationaleSheet:
            RecommendationRationaleSheet(
                rationale: SuggestedWorkoutRationale(
                    whyWorkout: "This session covers the remaining weekly volume for your chest and shoulders while keeping recovery balanced.",
                    exercises: [
                        SuggestedExerciseRationale(
                            exerciseName: "Bench Press",
                            whyExercise: "A compound press trains the chest with secondary shoulder and triceps work.",
                            whySetRep: "Three working sets of eight balances stimulus and fatigue."),
                        SuggestedExerciseRationale(
                            exerciseName: "Barbell Row",
                            whyExercise: "A horizontal pull balances pressing volume across the upper back.",
                            whySetRep: "Ten reps with a controlled tempo builds back volume without heavy axial loading.")
                    ]),
                citationIDs: Array(CitationRegistry.all.prefix(2).map(\.id)))
        case .readinessCheckInView:
            ReadinessCheckInView()
        case .recoveryOptionsView:
            RecoveryOptionsView(onResistance: { _ in }, onCardio: { _ in }, onYoga: {})
        case .muscleGroupQuickStartView:
            MuscleGroupQuickStartView(
                tiers: HomeDashboardPresenter.gapTiers(from: fixtures.volumeRows),
                onStart: { _ in },
                onPlan: { _ in })
        case .plannedWorkoutsListView:
            NavigationStack { PlannedWorkoutsListView() }
        case .homeHistoryDestinationView:
            if let session = fixtures.sampleSession(in: context) {
                NavigationStack {
                    HomeHistoryDestinationView(
                        route: .strength(session.id),
                        path: .constant(NavigationPath()))
                }
            } else {
                EmptyView()
            }
        case .missingWorkoutRouteView:
            NavigationStack { MissingWorkoutRouteView() }
        case .exerciseDetailScreenshotDestination:
            if let exercise = fixtures.exercise(named: "Bench Press", in: context) {
                NavigationStack {
                    ExerciseDetailScreenshotDestination(exerciseID: exercise.id)
                }
            } else {
                EmptyView()
            }
        case .preWorkoutCountdownView:
            PreWorkoutCountdownView(seconds: 10, onStart: {})
        case .repSchemePicker:
            NavigationStack {
                RepSchemePicker(plan: fixtures.builtInPlan, onStart: { _, _ in })
            }
        case .customRepEditor:
            NavigationStack {
                CustomRepEditor(plan: fixtures.builtInPlan, onStart: { _, _ in })
            }
        case .suggestExerciseView:
            if let request = fixtures.suggestedExerciseRequest {
                NavigationStack {
                    SuggestExerciseView(
                        request: request,
                        exerciseForName: { name in
                            fixtures.exercise(named: name, in: context)
                        },
                        onAdd: { _ in })
                }
            } else {
                EmptyView()
            }
        case .suggestedExerciseInfoView:
            NavigationStack {
                SuggestedExerciseInfoView(
                    name: "Bench Press",
                    initial: fixtures.exercise(named: "Bench Press", in: context))
            }
        case .suggestedCardioPreviewView:
            NavigationStack {
                SuggestedCardioPreviewView(
                    suggestion: fixtures.cardioSuggestion,
                    onStart: { _ in },
                    onSuggestAnother: { _ in })
            }
        case .workoutPlanEditor:
            NavigationStack {
                WorkoutPlanEditor(plan: fixtures.editablePlan, onStart: { _ in })
            }
        case .workoutSettingsSheet:
            WorkoutSettingsSheet(
                warmupMinutes: .constant(5),
                cooldownMinutes: .constant(5),
                restSeconds: .constant(90),
                autoStartRest: .constant(true),
                preWorkoutCountdown: .constant(10),
                autoEndOnIdle: .constant(true),
                idleTimeoutMinutes: .constant(10),
                plateRounding: .constant(false))
        case .repSchemeSheet:
            RepSchemeSheet(current: [8, 8, 8], onSelect: { _ in })
        case .cardioTypePickerView:
            NavigationStack {
                CardioTypePickerView(onSelect: { _ in }, onOther: { _, _, _, _ in })
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    var calendarScreens: some View {
        switch screen {
        case .calendarView:
            CalendarView()
        case .calendarScheduleFlowView:
            CalendarScheduleFlowView(kind: .strength, initialDate: Date(), onFinished: {})
        case .calendarStrengthPickerView:
            NavigationStack {
                CalendarStrengthPickerView(initialDate: Date(), onFinished: {})
            }
        case .calendarYogaPickerView:
            NavigationStack {
                CalendarYogaPickerView(initialDate: Date(), onFinished: {})
            }
        case .calendarCardioPickerView:
            NavigationStack {
                CalendarCardioPickerView(initialDate: Date(), onFinished: {})
            }
        case .calendarEditScheduleView:
            if let id = fixtures.editRecordID {
                CalendarEditScheduleView(
                    recordID: id,
                    title: fixtures.editTitle,
                    payloadData: fixtures.editPayloadData,
                    payloadVersion: fixtures.editPayloadVersion,
                    scheduledDate: fixtures.editScheduledDate,
                    durationMinutes: fixtures.editDurationMinutes,
                    repeatWeekdays: fixtures.editRepeatWeekdays,
                    onFinished: {})
            } else {
                EmptyView()
            }
        default:
            EmptyView()
        }
    }
}
#endif
