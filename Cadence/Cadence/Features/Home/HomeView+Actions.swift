import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import os
import CadencePhoneFeatures

extension HomeView {
    private static let healthIngestLog = OSLog(subsystem: "guru.parso.cladiron", category: "HealthIngestion")
    var contributionPromptAllowed: Bool {
        active.strengthSession == nil && pending == nil && !warmupCover.isPresented
    }

    static func dayString(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Invalidates the history-derived surfaces after a save/log/ingest/delete.
    /// Yields one main-actor turn first so the SwiftData change has propagated
    /// before reloading Home's explicit history snapshot and bumping the token.
    func markWorkoutHistoryChanged() {
        Task { @MainActor in
            await Task.yield()
            reloadHomeHistoryRecords()
            historyRefreshToken = UUID()
        }
    }

    /// A genuine, user-completed workout (cardio/interval/swim/logged) was saved:
    /// refresh history AND count it toward the optional contribution prompt.
    /// HealthKit ingest (`syncCardioFromHealth`) intentionally does NOT count;
    /// strength completion is counted separately via `active.finishedSummary`.
    func workoutSaved() {
        // Refresh every mounted history mirror (Home + Progress + Calendar)
        // through the shared notification; Home's receiver bumps its token.
        NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        ContributionCoordinator.recordWorkoutCompleted()
    }

    func logPlatformSet(_ request: CadencePlatformRequestStore.LogSetRequest) {
        guard let session = active.strengthSession else { return }
        let exercise = session.exercisesInOrder.first {
            $0.name.caseInsensitiveCompare(request.exerciseName) == .orderedSame
        } ?? (try? WorkoutRepository.findOrCreateExercise(named: request.exerciseName, in: context))
        guard let exercise else { return }
        _ = try? WorkoutRepository.addSet(to: session, exercise: exercise,
                                          weightKg: max(0, request.weightKg), reps: request.reps,
                                          rpe: nil, isWarmup: false, usesBodyweight: false,
                                          note: nil, completedAt: session.isLogged ? session.date : Date(),
                                          performedBy: nil, in: context)
        try? context.save()
        if active.presentedSurface == nil { active.present() }
        NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
    }


    func retryRouteFailure(_ failure: HomeRouteFailure) {
        switch failure {
        case .scheduledWorkout(let id):
            routeFailure = nil
            if let record = scheduledWorkouts.first(where: { $0.id == id }) {
                startScheduledWorkout(record)
            }
        }
    }
    /// Pulls any new Watch/Health-recorded cardio into the local store (FR-2.1).
    /// This runs after Home loads and on pull-to-refresh. The status is published
    /// so the user can see what is happening instead of experiencing a silent
    /// background import.
    func syncCardioFromHealth(_ trigger: CardioImportTrigger = .homeDisplay) async {
        let signpostID = OSSignpostID(log: Self.healthIngestLog)
        os_signpost(.begin, log: Self.healthIngestLog, name: "healthIngest", signpostID: signpostID)
        defer { os_signpost(.end, log: Self.healthIngestLog, name: "healthIngest", signpostID: signpostID) }
        await model.requestCardioImport(trigger)
    }
    /// Workouts completed today; coach recommendations stay in the coach and
    /// Start Workout surfaces rather than appearing as historical activity.
    var workoutsTodayRows: [WorkoutsTodayPresenter.Row] {
        cachedWorkoutsTodayRows
    }

    var recentCardioTypes: [WorkoutType] {
        cachedRecentCardioTypes
    }

    /// Rebuilds historical display projections once per refresh rather than once
    /// for every SwiftUI body evaluation. The model relationships are read from
    /// a background context so a Home refresh cannot fault a large history graph
    /// on the main actor. Active set-entry changes do not alter these rows;
    /// completion and edits bump `historyRefreshToken`.
    @discardableResult
    func refreshHomeActivitySnapshot() async -> Bool {
        let key = activityCacheKey
        if let cached = HomeActivityCache.shared.cached(for: key) {
            return apply(cached)
        }
        let signpostID = OSSignpostID(log: Self.healthIngestLog)
        os_signpost(.begin, log: Self.healthIngestLog, name: "homeActivityProjection", signpostID: signpostID)
        defer { os_signpost(.end, log: Self.healthIngestLog, name: "homeActivityProjection", signpostID: signpostID) }
        let now = Date()
        let projection: HomeActivityProjection
        if let container = cadenceModelContainer {
            // Immutable values only; no SwiftData model crosses the boundary.
            let passiveSamples = self.passiveSamples
            let userAge = settings.userAge
            let maximumHROverride = settings.cardioMaximumHROverride
            // Keep the last settled projection visible while a newer history
            // snapshot is computed off-main. Flipping ready false here made the
            // Coach card and skeleton flash on every completion/edit refresh.
            projection = await Task.detached(priority: .utility) { [container, now, passiveSamples, userAge, maximumHROverride] in
                let backgroundContext = ModelContext(container)
                let sessions = (try? WorkoutRepository.allSessions(backgroundContext)) ?? []
                let cardio = (try? WorkoutRepository.allCardio(backgroundContext)) ?? []
                let scheduled = (try? backgroundContext.fetch(FetchDescriptor<ScheduledWorkout>(
                    sortBy: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                             SortDescriptor(\ScheduledWorkout.title)]))) ?? []
                var recentCardioTypes: [WorkoutType] = []
                for workout in cardio
                    .filter({ $0.deletedAt == nil })
                    .sorted(by: { $0.start > $1.start }) {
                    let type: WorkoutType?
                    switch workout.typeValue {
                    case .run: type = .run
                    case .walk: type = .walk
                    case .cycle: type = .cycle
                    case .rowing: type = .rowing
                    case .swim: type = .swim
                    case .elliptical: type = .elliptical
                    case .stairClimber: type = .stairClimber
                    case .dance: type = .dance
                    case .hiit: type = .hiit
                    case .boxing: type = .boxing
                    case .other: type = nil
                    }
                    if let type, !recentCardioTypes.contains(type) {
                        recentCardioTypes.append(type)
                    }
                }
                let weekStart = WeeklyStats.weekStart(now: now)
                // Week-scoped outputs fetch only this week's rows (#710); the
                // all-time arrays above serve recentCardioTypes and heroActivity.
                let weekSessions = (try? WorkoutRepository.sessions(since: weekStart, in: backgroundContext)) ?? []
                let weekCardio = (try? WorkoutRepository.cardio(since: weekStart, in: backgroundContext)) ?? []
                let week = TodayActivityPresenter.weekEntries(sessions: weekSessions, cardio: weekCardio, now: now)
                let weeklyVolume = HomeWeeklyVolumeProjection.make(
                    sessions: weekSessions, since: weekStart, now: now)
                let profile = CardioIntensityProfile.forHome(
                    passiveSamples: passiveSamples, userAge: userAge, maximumHROverride: maximumHROverride)
                let weeklyCardio = WeeklyCardioAggregator.summarize(
                    weekCardio, since: weekStart, profile: profile, sessions: weekSessions)
                let activityDose = WeeklyActivityDoseAggregator.summarize(
                    cardio: weekCardio, sessions: weekSessions, since: weekStart, profile: profile,
                    aerobic: weeklyCardio)
                let mindful = (try? backgroundContext.fetch(FetchDescriptor<MindfulnessSession>())) ?? []
                let completedOffsets = HomeWeekCompletedOffsets.make(
                    sessions: sessions, cardio: cardio, mindfulness: mindful, weekStart: weekStart)
                return HomeActivityProjection(
                    weeklyCardio: weeklyCardio,
                    activityDose: activityDose,
                    today: WorkoutsTodayPresenter.historicalRows(
                        sessions: weekSessions, cardio: weekCardio, now: now),
                    weekStrength: week.strength,
                    weekCardio: week.cardio,
                    weeklyVolumeKg: WeeklyStats.volumeKg(
                        weekSessions.filter { $0.deletedAt == nil }, since: weekStart),
                    muscleHistory: HomeMuscleHistoryPresenter.make(
                        sessions: weekSessions, since: weekStart, now: now),
                    weeklyVolumeByPerformer: weeklyVolume.volumes,
                    weeklyVolumeKgByPerformer: weeklyVolume.tonnage,
                    weeklyVolumePerformers: weeklyVolume.performers,
                    muscleHistoryByPerformer: weeklyVolume.histories,
                    scheduledItems: scheduled.map(HomePlannedWorkoutsSection.rowInput)
                        .map(HomePlannedWorkoutsSection.item),
                    recentCardioTypes: recentCardioTypes,
                    heroActivity: TodayHeroActivityPresenter.make(
                        sessions: sessions, cardio: cardio, scheduled: scheduled, now: now),
                    completedDayOffsets: completedOffsets)
            }.value
            guard !Task.isCancelled else { return false }
        } else {
            let week = TodayActivityPresenter.weekEntries(sessions: sessions, cardio: cardio, now: now)
            let weeklyVolume = HomeWeeklyVolumeProjection.make(
                sessions: sessions, since: WeeklyStats.weekStart(now: now), now: now)
            // No store (previews/tests): weekly cardio stays the injected value fixture.
            projection = HomeActivityProjection(
                weeklyCardio: nil,
                activityDose: nil,
                today: WorkoutsTodayPresenter.historicalRows(sessions: sessions, cardio: cardio, now: now),
                weekStrength: week.strength,
                weekCardio: week.cardio,
                weeklyVolumeKg: WeeklyStats.volumeKg(
                    sessions.filter { $0.deletedAt == nil },
                    since: WeeklyStats.weekStart(now: now)),
                muscleHistory: HomeMuscleHistoryPresenter.make(
                    sessions: sessions,
                    since: WeeklyStats.weekStart(now: now),
                    now: now),
                weeklyVolumeByPerformer: weeklyVolume.volumes,
                weeklyVolumeKgByPerformer: weeklyVolume.tonnage,
                weeklyVolumePerformers: weeklyVolume.performers,
                muscleHistoryByPerformer: weeklyVolume.histories,
                scheduledItems: scheduledWorkouts.map(HomePlannedWorkoutsSection.item),
                recentCardioTypes: recentCardioTypesFromCurrentCardio,
                heroActivity: TodayHeroActivityPresenter.make(
                    sessions: sessions, cardio: cardio, scheduled: scheduledWorkouts, now: now),
                completedDayOffsets: HomeWeekCompletedOffsets.make(
                    sessions: sessions, cardio: cardio, mindfulness: mindfulnessSessions,
                    weekStart: WeeklyStats.weekStart(now: now)))
        }
        let applied = apply(projection)
        HomeActivityCache.shared.store(projection, for: key)
        return applied
    }

    /// Applies one background projection using value comparisons so a cache hit
    /// or identical refresh never publishes no-op state mutations into SwiftUI.
    @discardableResult
    private func apply(_ projection: HomeActivityProjection) -> Bool {
        var changed = false
        if cachedWorkoutsTodayRows != projection.today { cachedWorkoutsTodayRows = projection.today; changed = true }
        if cachedWeekStrengthEntries != projection.weekStrength { cachedWeekStrengthEntries = projection.weekStrength; changed = true }
        if cachedWeekCardioEntries != projection.weekCardio { cachedWeekCardioEntries = projection.weekCardio; changed = true }
        if cachedWeeklyVolumeKg != projection.weeklyVolumeKg { cachedWeeklyVolumeKg = projection.weeklyVolumeKg; changed = true }
        if cachedMuscleHistory != projection.muscleHistory { cachedMuscleHistory = projection.muscleHistory; changed = true }
        if cachedWeeklyVolumeByPerformer != projection.weeklyVolumeByPerformer { cachedWeeklyVolumeByPerformer = projection.weeklyVolumeByPerformer; changed = true }
        if cachedWeeklyVolumeKgByPerformer != projection.weeklyVolumeKgByPerformer { cachedWeeklyVolumeKgByPerformer = projection.weeklyVolumeKgByPerformer; changed = true }
        if cachedWeeklyVolumePerformers != projection.weeklyVolumePerformers { cachedWeeklyVolumePerformers = projection.weeklyVolumePerformers; changed = true }
        if cachedMuscleHistoryByPerformer != projection.muscleHistoryByPerformer { cachedMuscleHistoryByPerformer = projection.muscleHistoryByPerformer; changed = true }
        if cachedScheduledItems != projection.scheduledItems { cachedScheduledItems = projection.scheduledItems; changed = true }
        if cachedRecentCardioTypes != projection.recentCardioTypes { cachedRecentCardioTypes = projection.recentCardioTypes; changed = true }
        if cachedTodayHeroActivity != projection.heroActivity { cachedTodayHeroActivity = projection.heroActivity; changed = true }
        if cachedCompletedDayOffsets != projection.completedDayOffsets { cachedCompletedDayOffsets = projection.completedDayOffsets; changed = true }
        if let weeklyCardio = projection.weeklyCardio {
            if cachedWeeklyCardio != weeklyCardio { cachedWeeklyCardio = weeklyCardio; changed = true }
            if cachedWeeklyActivityDose != projection.activityDose { cachedWeeklyActivityDose = projection.activityDose; changed = true }
        }
        if !dashboardActivityReady { dashboardActivityReady = true; changed = true }
        if !homeActivityReady { homeActivityReady = true }
        return changed
    }

    private var recentCardioTypesFromCurrentCardio: [WorkoutType] {
        var result: [WorkoutType] = []
        for workout in cardio
            .filter({ $0.deletedAt == nil })
            .sorted(by: { $0.start > $1.start }) {
            let type: WorkoutType?
            switch workout.typeValue {
            case .run: type = .run
            case .walk: type = .walk
            case .cycle: type = .cycle
            case .rowing: type = .rowing
            case .swim: type = .swim
            case .elliptical: type = .elliptical
            case .stairClimber: type = .stairClimber
            case .dance: type = .dance
            case .hiit: type = .hiit
            case .boxing: type = .boxing
            case .other: type = nil
            }
            if let type, !result.contains(type) { result.append(type) }
        }
        return result
    }

    struct HomeActivityProjection: @unchecked Sendable {
        let weeklyCardio: WeeklyCardioSummary?
        let activityDose: WeeklyActivitySummary?
        let today: [WorkoutsTodayPresenter.Row]
        let weekStrength: [TodayActivityPresenter.Entry]
        let weekCardio: [TodayActivityPresenter.Entry]
        let weeklyVolumeKg: Double
        let muscleHistory: [HomeMuscleHistory]
        let weeklyVolumeByPerformer: [String: [MuscleGroup: Double]]
        let weeklyVolumeKgByPerformer: [String: Double]
        let weeklyVolumePerformers: [VolumeSummaryPerformer]
        let muscleHistoryByPerformer: [String: [HomeMuscleHistory]]
        let scheduledItems: [PlannedWorkoutsPresenter.Item]
        let recentCardioTypes: [WorkoutType]
        let heroActivity: TodayHeroActivitySnapshot
        let completedDayOffsets: Set<Int>
    }
    /// Tap-time lookup of today's scheduled row (never during render).
    @discardableResult
    func startTodayScheduledWorkout() -> Bool {
        guard let item = HomeTodaySchedulePresenter.featured(todayScheduledItems()),
              let row = scheduledWorkouts.first(where: { $0.id == item.recordID }) else {
            return false
        }
        startScheduledWorkout(row, occurrenceDayKey: item.occurrenceDayKey)
        return true
    }
    func openTodayWorkout(_ row: WorkoutsTodayPresenter.Row) {
        // Rows are produced by the background activity projection. Do not
        // require the parent's live @Query arrays to contain the record yet;
        // the destination owns a fresh query and resolves the stable ID there.
        guard let route = WorkoutsTodayPresenter.historyRoute(for: row) else { return }
        switch route {
        case .strength(let id):
            path.append(HistorySummaryRoute.strength(id))
        case .cardio(let id):
            path.append(HistorySummaryRoute.cardio(id))
        }
    }
    var weekStripSection: some View {
        _ = historyRefreshToken
        return WeekStripView(
            plan: coachPlan,
            balance: coachDecision.weeklyBalance,
            preferences: settings.coachSchedulePreferences,
            onTap: {
                Haptics.selection()
                switch HomePlanPresenter.weekStripTapRoute() {
                case .yourPlan:
                    path.append(HomeRoute.plannedWorkouts)
                }
            }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.weekStrip")
    }

    var weekActivity: (strength: [TodayActivityPresenter.Entry], cardio: [TodayActivityPresenter.Entry]) {
        (strength: cachedWeekStrengthEntries, cardio: cachedWeekCardioEntries)
    }
    var homeWeekHistoryEntries: [TodayActivityPresenter.Entry] {
        (cachedWeekStrengthEntries + cachedWeekCardioEntries)
            .sorted { $0.occurredAt > $1.occurredAt }
    }
    var homeReadinessTitle: String {
        todayReadiness == nil ? String(localized: "Readiness") : String(localized: "Today's readiness")
    }
    var homeReadinessSubtitle: String {
        guard let todayReadiness else { return String(localized: "Optional check-in") }
        return ReadinessCheckInPresenter.summary(for: todayReadiness)
    }
    var suggestedWorkoutFailurePresented: Binding<Bool> {
        Binding(
            get: { suggestedWorkoutFailure != nil },
            set: { if !$0 { suggestedWorkoutFailure = nil } })
    }
    func openWeekWorkout(_ entry: TodayActivityPresenter.Entry) {
        switch WorkoutsTodayPresenter.historyRoute(for: entry) {
        case .strength(let id):
            path.append(HistorySummaryRoute.strength(id))
        case .cardio(let id):
            path.append(HistorySummaryRoute.cardio(id))
        }
    }
    func resumeWeekSession(_ session: WorkoutSession) {
        Haptics.selection()
        active.resumeFromHome(session, heartbeat: WorkoutHeartbeatStore.read())
    }
    func resumeCard(_ session: WorkoutSession) -> some View {
        Button {
            resumeWeekSession(session)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.strengthtraining.traditional").font(CadenceType.title)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Resume \(session.title.isEmpty ? "Workout" : session.title)").font(CadenceType.bodySemibold)
                    Text("\(session.setsCount) sets logged").font(CadenceType.caption).foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(CadenceTheme.textSecondary)
            }
            .padding().frame(maxWidth: .infinity, alignment: .leading)
            .cadenceGlassBackground(
                in: RoundedRectangle(cornerRadius: 18, style: .continuous),
                tint: .green,
                interactive: true,
                fallback: AnyShapeStyle(.green.opacity(0.18)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("home.resume")
    }
    func handleInsightAction(_ action: Insight.Action) {
        switch action {
        case .addGapsToPlan(let deficits):
            pendingAddGapsDeficits = deficits
        case .revertToSafePlan:
            settings.coachPlanOverrideWeekKey = nil
            Haptics.selection()
        }
    }
    func confirmAddGaps() {
        Haptics.selection()
        settings.coachPlanOverrideWeekKey = AppSettings.weekKey(for: Date())
        pendingAddGapsDeficits = nil
    }
}
