import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Split out of HomeView+Dashboard.swift (2026-11) to stay under the
/// test-pyramid's 400-LOC cap once issue #619's weekly-credit wiring landed
/// alongside unrelated concurrent work in that file. No behavior change -
/// these are the same computed properties on the same `HomeView` extension,
/// just in a sibling file.
extension HomeView {
    /// Register destinations inside the NavigationStack that owns the screen.
    /// A destination modifier applied outside ThisWeekView's stack produces the
    /// system's blank warning destination for workout history routes.
    @ViewBuilder
    var dashboardNavigationRoot: some View {
        Group {
            if usesExternalNavigation {
                homeNavigationDestinations(dashboardScrollContent)
            } else {
                NavigationStack(path: pathBinding) {
                    homeNavigationDestinations(dashboardScrollContent)
                }
            }
        }
        // Warm-up is owned by RootTabView above the tab bar so the workout
        // cover can replace it without exposing Home for a frame.
    }

    @ViewBuilder
    var dashboardScrollContent: some View {
        Group {
            if surface == .today {
                todayDashboardContent
            } else {
                weeklyDashboardScroll
            }
        }
        .background { CadenceGlassBackdrop(tint: .green) }
        .onAppear { applyScreenshotLaunchRoute() }
        .navigationTitle(surface.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if surface == .today {
                // The Supporter badge is a status mark at the leading edge. The
                // two routine destinations sit together in one trailing glass
                // control; Strength/Cardio week are reached from This Week.
                ToolbarItem(placement: .topBarLeading) {
                    if let badge = HomeHeaderPresentation(isSupporter: contributions.store.isSupporter, showSupporterBadge: settings.showSupporterBadge).supporterBadge {
                        HStack(spacing: 4) {
                            Image(systemName: badge.systemImage)
                            Text(badge.text)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CadenceTheme.achievement)
                        .padding(.horizontal, badge.horizontalPadding)
                        .padding(.vertical, badge.verticalPadding)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(badge.accessibilityLabel)
                        .accessibilityIdentifier(badge.accessibilityIdentifier)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HomeTopBarActions(
                        onHistory: { path.append(HomeRoute.history) },
                        onSettings: { path.append(HomeRoute.settings) })
                }
            } else {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("weekSurface.done")
                }
            }
        }
    }

    /// Today is fully scrollable. The start list is inline rather than a
    /// floating popup, and each row starts its workout directly.
    private var todayDashboardContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                dashboardTopContent
                if resumeSession == nil {
                    workoutStartControls
                    NavigationLink {
                        MindfulnessHomeView()
                    } label: {
                        MindfulnessHomeCard()
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.mindfulness")
                }
                if let draft = currentPlanningDraft {
                    Button {
                        rootTabSelection.wrappedValue = .search
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "square.and.pencil")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.tint)
                                .frame(width: 34, height: 34)
                                .background(.tint.opacity(0.14), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Continue building")
                                    .font(.subheadline.weight(.semibold))
                                Text(draft.title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .frame(minHeight: 48)
                        .padding(.horizontal, 12)
                        .background(.background.secondary,
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.continueDraft")
                }
                if !isRegularWidth {
                    TodayMuscleCoverageCard(rows: dashboard.volume,
                                            coverage: dashboard.muscleCoverage(
                                                setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal),
                                            setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal) {
                        rootTabSelection.wrappedValue = .progress
                    }
                }
                if isRegularWidth {
                    HomeMuscleMapPairView(
                        dashboard: dashboard,
                        isLoading: !homeActivityReady,
                        muscleHistory: cachedMuscleHistory,
                        unit: settings.unit,
                        setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
                }
            }
            .id("week.top")
            .padding(.horizontal)
            .padding(.top, 20)
            .padding(.bottom)
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    private var weeklyDashboardScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    thisWeekContent
                }
                .id("week.top")
                .padding(.horizontal)
                .padding(.top, 20)
                .padding(.bottom)
            }
            .onReceive(NotificationCenter.default.publisher(for: .cadenceShowThisWeek)) { _ in
                guard surface != .today else { return }
                withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo("week.top", anchor: .top) }
            }
            .onChange(of: weekScrollTarget) { _, target in
                guard let target else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(target, anchor: .top)
                }
                weekScrollTarget = nil
            }
        }
    }
}
