import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {

    @ViewBuilder
    var dashboardTopContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This Week")
                .font(.headline)
                .padding(.leading, thisWeekTitleLeading)
                .padding(.bottom, 8)
            let display = WeeklyIntentPresenter.make(strength: dashboard.strength, cardio: dashboard.cardio)
            HStack(alignment: .center, spacing: 16) {
                WeeklyIntentRingsCard(display: display,
                                      tabSelection: rootTabSelection,
                                      compact: true)
                    .frame(width: CGFloat(ThisWeekCompactPresentation.ringDiameter),
                           height: CGFloat(ThisWeekCompactPresentation.ringDiameter))
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(ThisWeekCompactPresentation.rows(from: display)) { row in
                        Button {
                            weekSurface?.open(row.kind == .strength ? .strength : .cardio)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.kind == .strength
                                     ? String(localized: "Strength")
                                     : String(localized: "Cardio"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(row.value)
                                    .font(.headline.monospacedDigit())
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier(row.accessibilityIdentifier)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ThisWeekTitleWidthKey.self,
                    value: proxy.size.width
                )
            }
        }
        .onPreferenceChange(ThisWeekTitleWidthKey.self) { width in
            // The card's outer and inset padding are symmetric, so half of the
            // content width is the screen's exact horizontal midpoint.
            thisWeekTitleLeading = width / 2
        }
        .cadenceCard()
        if resumeSession != nil {
            todayHeroCard
        }
    }

    var workoutStartControls: some View {
        HomeWorkoutStartControls(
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
            onShowHistory: { path.append(HomeRoute.history) })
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
            unit: settings.unit,
            onOpenWorkout: { _ in },
            onOpenPlanned: { _ in },
            onResumeWorkout: { _ in },
            onStartWorkout: { _ in },
            onPlanWorkout: { _ in },
            onSuggestCardio: requestSuggestedCardio,
            onShowHistory: { })
    }

    private struct ThisWeekTitleWidthKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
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
