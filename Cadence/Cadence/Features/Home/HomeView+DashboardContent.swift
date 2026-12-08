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
        VStack(alignment: .leading, spacing: 12) {
            if isRegularWidth {
                HStack(alignment: .top, spacing: CGFloat(LayoutMetrics.sectionSpacing)) {
                    coachSaysPanel
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .cadenceCard()
                    thisWeekPanel
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .cadenceCard()
                }
            } else {
                coachSaysPanel
                thisWeekPanel
            }
            if resumeSession != nil {
                todayHeroCard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    var coachSaysPanel: some View {
        if !ScreenshotSupport.hidesCoachSays {
            CoachSaysView(context: weeklyCoachSaysContext,
                          cachePolicy: .daily,
                          isReady: coachSaysHistoryLoaded,
                          showsPlaceholderWhenEmpty: false)
        }
    }

    var thisWeekPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("This Week")
                .font(.headline)
                .padding(.bottom, 8)
            let display = WeeklyIntentPresenter.make(
                strength: dashboard.strength,
                cardio: dashboard.cardio,
                coverage: dashboard.muscleCoverage(
                    setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal),
                setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
            HStack(alignment: .center, spacing: 0) {
                WeeklyIntentRingsCard(display: display,
                                      tabSelection: rootTabSelection,
                                      compact: true)
                    .frame(width: CGFloat(ThisWeekCompactPresentation.ringDiameter),
                           height: CGFloat(ThisWeekCompactPresentation.ringDiameter))
                    .frame(maxWidth: .infinity, alignment: .center)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(ThisWeekCompactPresentation.rows(from: display)) { row in
                        let tint = WeeklyActivityTint.color(row.tintRole, cardio: row.isCardio)
                        Button {
                            weekSurface?.open(row.kind == .strength ? .strength : .cardio)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.kind == .strength
                                     ? String(localized: "Strength")
                                     : String(localized: "Cardio"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                HStack(alignment: .firstTextBaseline, spacing: 4) {
                                    Text(row.amountText)
                                        .font(.title3.weight(.bold).monospacedDigit())
                                    Text(row.unitText)
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .textCase(.uppercase)
                                }
                                .foregroundStyle(tint)
                                Text("More…")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(tint)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier(row.accessibilityIdentifier)
                        .accessibilityHint("Opens \(row.kind == .strength ? "Strength this week" : "Cardio this week")")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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

    var coachSaysHistorySignature: String {
        let strength = sessions.first.map { "\($0.id)-\($0.updatedAt.timeIntervalSince1970)" } ?? ""
        let cardio = cardio.first.map { "\($0.id)-\($0.updatedAt.timeIntervalSince1970)" } ?? ""
        return "\(sessions.count)|\(cardio.count)|\(strength)|\(cardio)"
    }

    var weeklyCoachSaysContext: CoachSaysContext {
        let weekStart = WeeklyStats.weekStart()
        let weekEnd = Calendar.current.date(byAdding: .day, value: 7, to: weekStart)
            ?? weekStart.addingTimeInterval(7 * 86_400)
        let strengthCount = sessions.filter {
            $0.date >= weekStart && $0.date < weekEnd && $0.countsAsStrengthHistory
        }.count
        let cardioCount = cardio.filter {
            $0.deletedAt == nil && $0.start >= weekStart && $0.start < weekEnd
        }.count
        let planned = ThisWeekWorkoutsPresenter.plannedThisWeek(cachedScheduledItems)
        let planRemaining = WeeklyPlanRemainingPresenter.remainingSessions(in: coachPlan)
        let plannedRemaining = max(planned.count, planRemaining)
        let todayTitle = planned.first {
            Calendar.current.isDateInToday($0.date)
        }?.title
        let setGoal = Double(settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
        let gaps = dashboard.volume
            .filter(\.isTracked)
            .map { ($0, max(0, setGoal - $0.sets)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(3)
            .map { "\($0.0.displayName) \(Int($0.0.sets.rounded()))/\(Int(setGoal)) sets" }
        return CoachSaysContexts.week(
            dashboard: dashboard,
            plannedRemaining: plannedRemaining,
            completedWorkouts: strengthCount + cardioCount,
            plannedTitles: planned.map(\.title),
            todayPlannedTitle: todayTitle,
            muscleGaps: gaps,
            lastWeekPRs: coachSaysHistory.lastWeekPRs,
            recentPRs: coachSaysHistory.recentPRs,
            progressTrends: coachSaysHistory.progressTrends,
            lastWeekHighlights: coachSaysHistory.lastWeekHighlights,
            consistencyLine: coachSaysHistory.consistencyLine,
            highlight: (coachSaysHistory.recentPRs.first
                ?? coachSaysHistory.lastWeekPRs.first).map {
                    CoachSaysHighlight(text: $0, kind: .personalRecord)
                })
    }

    var workoutStartControls: some View {
        HomeWorkoutStartControls(
            onQuickLift: startQuickLift,
            onQuickCardio: startQuickCardio,
            onSuggested: { openTodaySuggestion() },
            onCardio: { start($0) },
            onCustomCardio: { startOtherCardio(description: $0, gps: $1) },
            onSuggestedCardio: requestSuggestedCardio)
    }

    /// Rows for the compact dual card; empty keeps the existing hero. Only the
    /// normal generated recommendation is replaced: loading, in-progress,
    /// scheduled, recovery/pain, and completed-day states keep the hero.

    private var todayHeroCard: some View {
        Group {
            if let session = resumeSession {
                VStack(alignment: .leading, spacing: 8) {
                    Text("In progress").font(.subheadline).foregroundStyle(.secondary)
                    Text(session.title.isEmpty ? String(localized: "Workout") : session.title)
                        .font(.headline)
                    Button {
                        if active.strengthSession?.id != session.id {
                            active.adopt(session, heartbeat: WorkoutHeartbeatStore.read())
                        }
                        active.present()
                    } label: {
                        Label("Resume workout", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .font(.headline)
                    .cadenceGlassButton(prominent: true, tint: CadenceTheme.accent)
                    .accessibilityIdentifier("home.resumeStrength")
                }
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
            completedEntries: homeWeekHistoryEntries,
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
            completedEntries: [],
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
