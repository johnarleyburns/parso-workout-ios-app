import SwiftUI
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

    @ViewBuilder
    var dashboardTopContent: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            coachSaysPanel
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    var coachSaysPanel: some View {
        // Home's Coach says is intentionally one thing only: this week's
        // completed history, or last week's history plus an invitation, or a
        // generic invitation. Observations are no longer supplied here.
        if !ScreenshotSupport.hidesCoachSays {
            let history = homeWeeklyCoachHistory
            CoachSaysView(context: CoachSaysContexts.weeklyHistory(history),
                          cachePolicy: .daily,
                          isReady: true,
                          placeholderText: history.fallbackText,
                          showsPlaceholderWhenEmpty: true)
        }
    }

    var homeWeeklyCoachHistory: HomeWeeklyCoachHistory {
        let now = Date()
        let scheduled = HomeTodaySchedulePresenter.coachItems(todayScheduledItems(now: now))
        return HomeWeeklyCoachHistory.make(sessions: sessions, cardio: cardio,
                                           mindfulness: mindfulnessSessions,
                                           now: now,
                                           weather: recommendationState.weather,
                                           recommendation: recommendationState.recommendation,
                                           scheduledToday: scheduled)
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
        } else if arguments.contains("-CadenceScreenshotWorkout") {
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
            onQuickLift: startQuickLift,
            onQuickCardio: startQuickCardio,
            onIntervals: {
                guard active.liveWorkout.active == nil else {
                    showWorkoutConflict = true
                    return
                }
                intervalType = .hiit
            },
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
