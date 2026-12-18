import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Value state for Home's recommendation card. Kept in one @State property so
/// HomeView.swift stays under the view LOC budget.
struct HomeRecommendationViewState: Equatable {
    var recommendation: HomeRecommendation?
    var weather: WorkoutWeatherSnapshot?
    var contextKey: String?

    init(recommendation: HomeRecommendation? = nil,
         weather: WorkoutWeatherSnapshot? = nil,
         contextKey: String? = nil) {
        self.recommendation = recommendation
        self.weather = weather
        self.contextKey = contextKey
    }
}

/// Task identity for refreshing the recommendation off the render path.
struct HomeRecommendationRefreshKey: Equatable {
    let dayKey: String
    let timeBucket: String
    let historyToken: UUID
    let sessionCount: Int
    let cardioCount: Int
    let weeklyIntent: HomeWeeklyIntentSnapshot?
    let dashboardActivityReady: Bool
    let weeklySetsGoal: Int
    let trackedMuscles: Set<MuscleGroup>
    let excludedCardioTypes: Set<CardioType>
    let preferredSetsPerExercise: Int
    let trainingGoal: TrainingGoal
    let preferredWorkoutStyle: SuggestedWorkoutStyle
    let weather: WorkoutWeatherSnapshot?
    let scheduledToday: [HomeScheduledActivity]
}

extension HomeView {
    @ViewBuilder
    var homeRecommendedForYouCard: some View {
        if let recommendation = recommendationState.recommendation {
            HomeRecommendedForYouCard(
                recommendation: recommendation,
                onStart: { startHomeRecommendation(recommendation) },
                onShowAnother: { showAnotherHomeRecommendation() })
        } else {
            HomeRecommendedForYouLoadingCard()
        }
    }

    @ViewBuilder
    var homeRecommendAnotherWorkoutCard: some View {
        if let recommendation = recommendationState.recommendation {
            HomeRecommendAnotherWorkoutCard(
                recommendation: recommendation,
                onStart: { startHomeRecommendation(recommendation) },
                onShowAnother: { showAnotherHomeRecommendation() })
        } else {
            HomeRecommendAnotherWorkoutLoadingCard()
        }
    }

    /// P054: exactly one Today hero. Priority comes from DashboardLayoutPolicy:
    /// active/resumable → earliest eligible scheduled item today → eligible
    /// recommendation → existing rest-day state → no hero (launch choices only).
    @ViewBuilder
    var homeTodayScheduleOrRecommendationContent: some View {
        let scheduled = todayScheduledItems()
        let skipped = HomeTodaySchedulePresenter.featured(todaySkippedItems())
        let selection = todayHeroSelection(scheduled: scheduled)
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            switch selection {
            case .resume:
                todayResumeHeroCard
            case .plan(let id):
                if let item = plannedHeroItem(id: id, in: scheduled) {
                    HomeTodayScheduleCard(
                        item: item,
                        onStart: { startTodayScheduledWorkout(item) },
                        onReschedule: { rescheduleTodayScheduledWorkout(item) },
                        onSkip: { skipTodayScheduledWorkout(item) })
                    if recommendationState.recommendation != nil {
                        homeRecommendAnotherWorkoutCard
                    }
                }
            case .recommendation:
                homeRecommendedForYouCard
            case .rest:
                HomeRestDayHeroCard(reason: homeRestDayReason) {
                    recoveryOptionsPresented = true
                }
            case .none:
                HomeRecommendedForYouLoadingCard()
            }
            if let skipped {
                HomeTodaySkippedScheduleRow(item: skipped) {
                    restoreTodayScheduledWorkout(skipped)
                }
            }
        }
    }

    func todayScheduledCandidates(_ items: [HomeTodayScheduledItem])
        -> [DashboardLayoutPolicy.ScheduledCandidate] {
        items.enumerated().map { index, item in
            let eligible = item.status == .scheduled || item.status == .started
                || item.status == .rescheduled
            return DashboardLayoutPolicy.ScheduledCandidate(
                id: item.occurrenceID,
                scheduledTime: item.scheduledDate,
                order: index,
                isEligibleToday: eligible)
        }
    }

    func todayHeroSelection(scheduled: [HomeTodayScheduledItem])
        -> DashboardLayoutPolicy.HeroSelection {
        let activeOrResumable = resumeSession != nil || active.liveWorkout.active != nil
        return DashboardLayoutPolicy.selectHero(
            resume: activeOrResumable,
            scheduled: todayScheduledCandidates(scheduled),
            hasRecommendation: recommendationState.recommendation != nil,
            hasRestState: homeRestDayState)
    }

    func plannedHeroItem(id: String,
                         in scheduled: [HomeTodayScheduledItem]) -> HomeTodayScheduledItem? {
        scheduled.first { $0.occurrenceID == id }
            ?? HomeTodaySchedulePresenter.featured(scheduled)
    }

    var homeRestDayState: Bool {
        guard recommendationState.recommendation == nil,
              coachSnapshotReady, dashboardActivityReady else { return false }
        let kind = coachDecision.primary.kind
        return kind == .rest || kind == .recovery
    }

    var homeRestDayReason: String? {
        let subtitle = coachDecision.primary.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return subtitle.isEmpty ? nil : subtitle
    }

    var homeSuppressStarts: Bool {
        resumeSession != nil || active.liveWorkout.active != nil
    }

    func scheduledPayloads() -> [UUID: ScheduledWorkoutPayload] {
        var payloads: [UUID: ScheduledWorkoutPayload] = [:]
        for row in scheduledWorkouts {
            if let payload = try? ScheduledWorkoutStore.decodePayload(row.payloadData,
                                                                      version: row.payloadVersion) {
                payloads[row.id] = payload
            }
        }
        return payloads
    }

    private func scheduledModalities() -> [UUID: HomeWorkoutModality] {
        scheduledPayloads().mapValues(\.modality)
    }

    /// Live today's occurrences built from the Home @Query, including
    /// repeating schedules and their snapshot modality.
    func todayScheduledItems(now: Date = Date(),
                             calendar: Calendar = .current) -> [HomeTodayScheduledItem] {
        let snapshots = scheduledWorkouts.map(ScheduledWorkoutSnapshot.init(record:))
        return HomeTodaySchedulePresenter.items(records: snapshots,
                                                modalities: scheduledModalities(),
                                                now: now,
                                                calendar: calendar)
    }

    func todaySkippedItems(now: Date = Date(),
                           calendar: Calendar = .current) -> [HomeTodayScheduledItem] {
        let snapshots = scheduledWorkouts.map(ScheduledWorkoutSnapshot.init(record:))
        return HomeTodaySchedulePresenter.skippedItems(records: snapshots,
                                                       modalities: scheduledModalities(),
                                                       now: now,
                                                       calendar: calendar)
    }

    func startTodayScheduledWorkout(_ item: HomeTodayScheduledItem) {
        Haptics.selection()
        guard let record = scheduledWorkouts.first(where: { $0.id == item.recordID }) else { return }
        startScheduledWorkout(record, occurrenceDayKey: item.occurrenceDayKey)
    }

    func rescheduleTodayScheduledWorkout(_ item: HomeTodayScheduledItem) {
        Haptics.selection()
        rescheduleTarget = OccurrenceRescheduleTarget(
            recordID: item.recordID,
            occurrenceDayKey: item.occurrenceDayKey,
            title: item.title,
            scheduledDate: item.scheduledDate)
    }

    func skipTodayScheduledWorkout(_ item: HomeTodayScheduledItem) {
        Haptics.selection()
        do {
            guard try ScheduledWorkoutStore.skipOccurrence(
                recordID: item.recordID,
                occurrenceDayKey: item.occurrenceDayKey,
                in: context) else {
                scheduleActionError = String(localized: "This scheduled workout could not be updated.")
                return
            }
            NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                            object: item.recordID)
        } catch {
            scheduleActionError = error.localizedDescription
        }
    }

    func restoreTodayScheduledWorkout(_ item: HomeTodayScheduledItem) {
        Haptics.selection()
        do {
            guard try ScheduledWorkoutStore.restoreOccurrence(
                recordID: item.recordID,
                occurrenceDayKey: item.occurrenceDayKey,
                in: context) else {
                scheduleActionError = String(localized: "This scheduled workout could not be updated.")
                return
            }
            NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                            object: item.recordID)
        } catch {
            scheduleActionError = error.localizedDescription
        }
    }

    var homeRecommendationRefreshKey: HomeRecommendationRefreshKey {
        let now = Date()
        return HomeRecommendationRefreshKey(
            dayKey: Self.dayString(now),
            timeBucket: WorkoutTimeOfDay(date: now).rawValue,
            historyToken: historyRefreshToken,
            sessionCount: sessions.count,
            cardioCount: cardio.count,
            weeklyIntent: weeklyIntent,
            dashboardActivityReady: dashboardActivityReady,
            weeklySetsGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
            trackedMuscles: settings.coachSchedulePreferences.trackedMuscleGroups,
            excludedCardioTypes: settings.excludedCardioTypes,
            preferredSetsPerExercise: settings.coachSchedulePreferences.desiredSetsPerExercise,
            trainingGoal: settings.trainingGoal,
            preferredWorkoutStyle: settings.preferredWorkoutStyle,
            weather: recommendationState.weather,
            scheduledToday: HomeTodaySchedulePresenter.recommendationContexts(
                todayScheduledItems(now: now)))
    }

    func homeRecommendationContextKey(now: Date) -> String {
        let sets = dashboard.volume.reduce(0.0) { $0 + $1.sets }
        let cardioDetail = dashboard.cardioDetail
        let scheduleKey = todayScheduledItems(now: now).map {
            "\($0.recordID.uuidString)@\(Int($0.scheduledDate.timeIntervalSince1970))#\($0.title)"
        }.joined(separator: ",")
        return [
            Self.dayString(now),
            WorkoutTimeOfDay(date: now).rawValue,
            historyRefreshToken.uuidString,
            "\(sessions.count)", "\(cardio.count)",
            weeklyIntent?.weekKey ?? "-",
            dashboardActivityReady ? "ready" : "settling",
            "\(Int((sets * 10).rounded()))",
            "\(Int((cardioDetail.moderateEquivalentMinutes * 10).rounded()))",
            "\(Int((cardioDetail.targetMinutes * 10).rounded()))",
            settings.trainingGoal.rawValue,
            settings.preferredWorkoutStyle.rawValue,
            scheduleKey,
        ].joined(separator: ":")
    }

    func refreshHomeRecommendation() async {
        guard surface == .today else { return }
        // Stay on the fixed-height spinner until the activity projection has
        // settled. Generating on every intermediate startup key was what made
        // the card flash several different workouts.
        guard HomeRecommendationLoadingPolicy.canGenerate(
            activitySettled: dashboardActivityReady) else { return }
        let now = Date()
        let contextKey = homeRecommendationContextKey(now: now)
        if HomeRecommendationLoadingPolicy.shouldGenerate(
            current: recommendationState.recommendation,
            contextKey: recommendationState.contextKey,
            newContextKey: contextKey,
            activitySettled: dashboardActivityReady) {
            await generateHomeRecommendation(weather: recommendationState.weather, now: now,
                                             excludingCurrent: false)
            recommendationState.contextKey = contextKey
        }
        // Weather is best-effort and arrives after the first card render so a
        // location/WeatherKit wait never delays Home.
        let weather = await HomeWeatherProvider.shared.currentWeather()
        guard !Task.isCancelled else { return }
        guard weather != recommendationState.weather else { return }
        recommendationState.weather = weather
        if let current = recommendationState.recommendation,
           current.isOutdoor, let weather, weather.isOutdoorUnsafe {
            await generateHomeRecommendation(weather: weather, now: Date(),
                                             excludingCurrent: true)
        } else if recommendationState.recommendation == nil {
            await generateHomeRecommendation(weather: weather, now: Date(),
                                             excludingCurrent: false)
        }
    }

    func generateHomeRecommendation(weather: WorkoutWeatherSnapshot?,
                                    now: Date,
                                    excludingCurrent: Bool) async {
        var recentIDs = HomeRecommendationHistoryStore.recentIDs(now: now)
        if excludingCurrent, let currentID = recommendationState.recommendation?.id {
            recentIDs.removeAll { $0 == currentID }
            recentIDs.insert(currentID, at: 0)
        }
        let recent = recentIDs
        let setsByMuscle = Dictionary(uniqueKeysWithValues: dashboard.volume.map {
            ($0.group, $0.sets)
        })
        let trackedMuscles = settings.coachSchedulePreferences.trackedMuscleGroups
        let weeklySetsGoal = settings.coachSchedulePreferences.weeklySetsPerMuscleGoal
        let cardioMinutes = dashboard.cardioDetail.moderateEquivalentMinutes
        let cardioTargetMinutes = dashboard.cardioDetail.targetMinutes
        let excludedCardioTypes = settings.excludedCardioTypes
        let preferredSetsPerExercise = settings.coachSchedulePreferences.desiredSetsPerExercise
        let trainingGoal = settings.trainingGoal
        let preferredWorkoutStyle = settings.preferredWorkoutStyle
        let scheduledToday = HomeTodaySchedulePresenter.recommendationContexts(
            todayScheduledItems(now: now))
        let container = cadenceModelContainer
        let token = UUID()
        recommendationGenerationToken = token
        let recommendation = await Task.detached(priority: .userInitiated) {
            let history = HomeRecommendationInput.loadHistory(container: container, now: now)
            let input = HomeRecommendationInput.make(
                weeklySetsByMuscle: setsByMuscle,
                trackedMuscles: trackedMuscles,
                weeklySetsGoal: weeklySetsGoal,
                cardioMinutes: cardioMinutes,
                cardioTargetMinutes: cardioTargetMinutes,
                history: history,
                excludedCardioTypes: excludedCardioTypes,
                recentRecommendationIDs: recent,
                weather: weather,
                now: now,
                preferredSetsPerExercise: preferredSetsPerExercise,
                trainingGoal: trainingGoal,
                preferredWorkoutStyle: preferredWorkoutStyle,
                scheduledToday: scheduledToday)
            return HomeRecommendationEngine.recommend(input: input)
        }.value
        guard !Task.isCancelled, recommendationGenerationToken == token else { return }
        recommendationState.recommendation = recommendation
        HomeRecommendationHistoryStore.record(id: recommendation.id, now: now)
    }

    func showAnotherHomeRecommendation() {
        Haptics.selection()
        let now = Date()
        let weather = recommendationState.weather
        Task { @MainActor in
            await generateHomeRecommendation(weather: weather, now: now,
                                             excludingCurrent: true)
        }
    }

    func startHomeRecommendation(_ recommendation: HomeRecommendation) {
        Haptics.selection()
        switch recommendation.choice {
        case .strength(let routine):
            let plan = EditablePlan.from(
                plan: routine.plan,
                ladder: nil,
                unit: settings.unit,
                warmupMinutes: settings.warmupMinutes,
                cooldownMinutes: settings.cooldownMinutes)
            workoutEditorPlan = plan
        case .cardio(let type, let indoor):
            let duration = recommendation.durationMinutes ?? 20
            if !indoor, type.usesGPS {
                startOutdoorWithGoal(type)
            } else {
                let suggestion = CardioSuggestion(
                    type: type,
                    durationMinutes: duration,
                    intensity: .moderate,
                    indoor: indoor,
                    rationale: recommendation.reason,
                    citationIDs: [CitationRegistry.piercy2018PhysicalActivityGuidelines.id])
                launchSuggestedCardio(suggestion)
            }
        }
    }
}
