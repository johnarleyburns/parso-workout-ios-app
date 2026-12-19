import SwiftUI
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// iPad (regular width) gets the dashboard's two-column and four-column
    /// arrangements. Compact iPhone and the dedicated weekly roots keep the
    /// existing single-column flow.
    var isRegularWidth: Bool {
        horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
    }

    /// `homeCoachPresentation` and `homeWeeklyCoachHistory` are projected once
    /// by HomeView+DashboardScroll and passed here as `presentation`/history,
    /// so the card, weekly strip and Why share one immutable value.
    @ViewBuilder
    func dashboardTopContent(presentation: HomeCoachPresentation,
                             history: HomeWeeklyCoachHistory,
                             containerWidth: Double) -> some View {
        // Weekly history is projected once by homeWeeklyCoachHistory in
        // HomeView+CoachPresentation and passed here as projection.history.
        let metrics = HomeCoachLayout.metrics(
            containerWidth: containerWidth,
            typeScale: dynamicTypeSize.homeCoachScale,
            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
            localeIdentifier: Locale.current.identifier)
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            coachSaysPanel(presentation: presentation, containerWidth: containerWidth)
            secondarySlot(presentation: presentation,
                          history: history,
                          metrics: metrics,
                          weekStart: currentWeekStart)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    func coachSaysPanel(presentation: HomeCoachPresentation,
                        containerWidth: Double) -> some View {
        if !ScreenshotSupport.hidesCoachSays {
            HomeCoachSaysCard(
                presentation: presentation,
                containerWidth: containerWidth,
                onPrimary: { performHomeCoachPrimary(presentation) },
                onAlternate: { performHomeCoachAlternate(presentation) },
                onViewThisWeek: { rootTabSelection.wrappedValue = .progress },
                onOpenSourceWorkout: openHomeCoachWorkoutSummary,
                onEnableWeather: { path.append(HomeRoute.coachInsightsSettings) },
                onOpenWeatherSettings: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                },
                onRetryWeather: {
                    Task { @MainActor in await refreshHomeRecommendation() }
                })
        }
    }

    /// One fixed 75 pt default slot for either weekly progress or the
    /// scheduled indoor alternative. Swapping content never resizes the slot
    /// or moves the Start a workout controls underneath it.
    @ViewBuilder
    func secondarySlot(presentation: HomeCoachPresentation,
                       history: HomeWeeklyCoachHistory,
                       metrics: HomeCoachSlotMetrics,
                       weekStart: Date) -> some View {
        ZStack(alignment: .center) {
            if presentation.intent == .scheduled,
               let alternate = scheduledIndoorAlternative(from: presentation) {
                Button {
                    Haptics.selection()
                    homeCoachIndoorPreview = alternate
                } label: {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: alternate.symbol)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(CadenceTheme.raisedSurface, in: Circle())
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Indoor alternative")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Text("Preview without changing your schedule")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(CadenceTheme.cardBackground,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.coachSays.indoorPreview")
            } else {
                HomeWeeklyCompletionStrip(
                    weekStart: weekStart,
                    strength: history.thisWeek.strengthSessions,
                    cardio: history.thisWeek.cardioSessions,
                    yoga: history.thisWeek.yogaSessions,
                    completedDayOffsets: homeCompletedDayOffsets,
                    onProgress: { rootTabSelection.wrappedValue = .progress })
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: CGFloat(metrics.secondaryHeight),
               maxHeight: CGFloat(metrics.secondaryHeight),
               alignment: .center)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.coachSays.secondary")
    }

    func scheduledIndoorAlternative(from presentation: HomeCoachPresentation) -> HomeRecommendation? {
        guard let alternate = presentation.alternateRoute,
              case .recommendation(let recommendation) = alternate else { return nil }
        return recommendation
    }

    /// Additional Coach Says actions live below the fixed launch section so
    /// the reserved card never grows a second action row.
    @ViewBuilder
    func coachSaysAdditionalActions(presentation: HomeCoachPresentation) -> some View {
        if let title = presentation.alternateTitle,
           let route = presentation.alternateRoute,
           presentation.intent != .loading,
           !(presentation.intent == .scheduled && scheduledIndoorAlternative(from: presentation) != nil) {
            Button {
                Haptics.selection()
                if route == .viewThisWeek {
                    rootTabSelection.wrappedValue = .progress
                } else {
                    performHomeCoachAlternate(presentation)
                }
            } label: {
                Text(title)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
            }
            .buttonStyle(.plain)
            .foregroundStyle(CadenceTheme.accentText)
            .cadenceFont(.bodySemibold)
            .accessibilityIdentifier("home.coachSays.alternate")
        }
    }

    private var currentWeekStart: Date {
        MondayFirstCalendar.make()
            .dateInterval(of: .weekOfYear, for: Date())?.start
            ?? WeeklyStats.weekStart(now: Date())
    }

    private var homeCompletedDayOffsets: Set<Int> {
        let calendar = MondayFirstCalendar.make()
        let start = currentWeekStart
        var days = Set<Date>()
        for session in sessions where session.deletedAt == nil && session.countsAsStrengthHistory {
            days.insert(calendar.startOfDay(for: session.date))
        }
        for workout in cardio where workout.deletedAt == nil && workout.end != nil {
            days.insert(calendar.startOfDay(for: workout.start))
        }
        for session in mindfulnessSessions where session.kind == .yoga && session.endedAt != nil {
            days.insert(calendar.startOfDay(for: session.start))
        }
        var offsets = Set<Int>()
        for day in days {
            let offset = calendar.dateComponents([.day], from: start, to: day).day ?? -1
            if offset >= 0 && offset < 7 { offsets.insert(offset) }
        }
        return offsets
    }

    /// Debug-only launch hooks used by the reproducible iPad screenshot job.
    /// They are inert in Release and never appear in normal navigation.
    func applyScreenshotLaunchRoute() {
        #if DEBUG
        guard path.isEmpty else { return }
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-CadenceScreenshotEquipment") {
            path.append(HomeRoute.equipmentRestrictions)
        } else if arguments.contains("-CadenceScreenshotSettings") {
            path.append(HomeRoute.settings)
        } else if arguments.contains("-CadenceScreenshotPrograms") {
            path.append(HomeRoute.savedWorkouts)
        } else if arguments.contains("-CadenceScreenshotCoach") {
            path.append(HomeRoute.coach)
        } else if arguments.contains("-CadenceScreenshotFind") {
            rootTabSelection.wrappedValue = .search
        } else if arguments.contains("-CadenceScreenshotProgress") {
            rootTabSelection.wrappedValue = .progress
        } else if arguments.contains("-CadenceScreenshotWorkout")
                    || arguments.contains("-CadenceScreenshotSetEntry")
                    || arguments.contains("-CadenceScreenshotSuggestExercise") {
            if active.strengthSession == nil,
               let session = ScreenshotSupport.makeScreenshotWorkout(in: context) {
                active.startStrength(session)
            }
        } else if arguments.contains("-CadenceScreenshotExerciseHowTo")
                    || arguments.contains("-CadenceScreenshotExerciseMuscles") {
            if let exercise = ScreenshotSupport.screenshotExercise(named: "Bench Press",
                                                                   in: context) {
                path.append(HomeRoute.exerciseDetail(exercise.id))
            }
        }
        #endif
    }

    var workoutStartControls: some View {
        HomeWorkoutStartControls(
            recentCardioTypes: recentCardioTypes,
            onQuickLift: startQuickLift,
            onRoutines: { path.append(HomeRoute.savedWorkouts) },
            onYoga: { yogaHomePresented = true },
            onSuggested: { openTodaySuggestion() },
            onCardio: { start($0) },
            onCustomCardio: { startOtherCardio(description: $0, gps: $1, mode: $2, intervalProtocolID: $3) },
            onSuggestedCardio: requestSuggestedCardio)
    }

    /// Rows for the compact dual card; empty keeps the existing hero. Only the
    /// normal generated recommendation is replaced: loading, in-progress,
    /// scheduled, recovery/pain, and completed-day states keep the hero.

    /// Internal bridge used by the unified Today hero in HomeView+Recommendation.
    var todayResumeHeroCard: some View { todayHeroCard }

    private var todayHeroCard: some View {
        Group {
            if let session = resumeSession {
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    Text("In progress")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                    Text(session.title.isEmpty ? String(localized: "Workout") : session.title)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if session.setsCount > 0 {
                        Text("\(session.setsCount) sets logged")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    Button {
                        resumeWeekSession(session)
                    } label: {
                        Label("Resume workout", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadencePrimaryButtonStyle())
                    .accessibilityIdentifier("home.resumeStrength")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cadenceCard(.hero)
                .accessibilityIdentifier("home.hero")
            }
        }
    }

    var dashboardStrengthContent: some View {
        HomeWeekDashboardSection(
            dashboard: dashboard,
            scope: .strength,
            detailSelection: $weeklyDetailSelection,
            muscleMapPanel: $weeklyMuscleMapPanel,
            plannedItems: ThisWeekWorkoutsPresenter.plannedThisWeek(cachedScheduledItems),
            inProgressSessions: ThisWeekWorkoutsPresenter.inProgressThisWeek(sessions: sessions),
            completedEntries: cachedWeekStrengthEntries,
            muscleHistory: cachedMuscleHistory,
            muscleHistoryByPerformer: cachedMuscleHistoryByPerformer,
            weeklyVolumeByPerformer: cachedWeeklyVolumeByPerformer,
            weeklyVolumeKgByPerformer: cachedWeeklyVolumeKgByPerformer,
            weeklyVolumePerformers: cachedWeeklyVolumePerformers,
            totalVolumeKg: weeklyVolumeKg,
            setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
            // The restored recommendation already carries last-known weekly
            // sets. Render those rows immediately and replace their values
            // when the full projection lands; never block the Sets surface on
            // unrelated coach/HealthKit work.
            isVolumeLoading: false,
            unit: settings.unit,
            onOpenWorkout: openWeekWorkout,
            onOpenPlanned: { path.append(HomeRoute.plannedWorkoutDetail($0)) },
            onResumeWorkout: resumeWeekSession,
            onStartWorkout: { session in
                _ = active.startStrength(session)
            },
            onPlanWorkout: { plan in
                workoutEditorPlan = plan
            },
            onSuggestCardio: requestSuggestedCardio,
            onShowHistory: { path.append(HomeRoute.history) },
            onSetTarget: { goalsPresented = true })
    }

    var dashboardCardioContent: some View {
        HomeWeekDashboardSection(
            dashboard: dashboard,
            scope: .cardio,
            detailSelection: $weeklyDetailSelection,
            muscleMapPanel: $weeklyMuscleMapPanel,
            plannedItems: [],
            inProgressSessions: [],
            completedEntries: cachedWeekCardioEntries,
            muscleHistory: [],
            muscleHistoryByPerformer: [:],
            weeklyVolumeByPerformer: [:],
            weeklyVolumeKgByPerformer: [:],
            weeklyVolumePerformers: [],
            totalVolumeKg: 0,
            setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
            unit: settings.unit,
            onOpenWorkout: { _ in },
            onOpenPlanned: { _ in },
            onResumeWorkout: { _ in },
            onStartWorkout: { _ in },
            onPlanWorkout: { _ in },
            onSuggestCardio: requestSuggestedCardio,
            onShowHistory: { },
            onSetTarget: { goalsPresented = true })
    }

    @ViewBuilder
    var thisWeekContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch surface {
            case .strength:
                dashboardStrengthContent
            case .cardio:
                dashboardCardioContent
            case .today:
                EmptyView()
            }
        }
    }
}
