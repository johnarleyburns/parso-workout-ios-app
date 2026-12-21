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
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .onAppear { applyScreenshotLaunchRoute() }
        .navigationTitle(surface.title)
        .navigationBarTitleDisplayMode(.large)
        .modifier(TodayNavigationBarModifier(hidden: surface == .today))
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
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.achievementText)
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
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                        .accessibilityIdentifier("weekSurface.done")
                }
            }
        }
    }

    /// P054 Today: one page scroll with a single hero, 2 × 2 launch tiles,
    /// recent cardio, remaining schedule, saved/weekly destinations, Yoga,
    /// observations and coverage. Tablet places hero + launch shortcuts leading
    /// and everything else trailing through DashboardLayoutPolicy.
    private var todayDashboardContent: some View {
        CadenceAdaptivePage { layout in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    TodayScreenHeader(
                        dateText: headerDateText,
                        supporterBadge: HomeHeaderPresentation(
                            isSupporter: contributions.store.isSupporter,
                            showSupporterBadge: settings.showSupporterBadge).supporterBadge,
                        onHistory: { path.append(HomeRoute.history) },
                        onSettings: { path.append(HomeRoute.settings) })
                    Group {
                        if layout.columns == 2, let leadingWidth = layout.leadingWidth {
                            HStack(alignment: .top, spacing: layout.columnGap) {
                                todayPrimaryColumn(containerWidth: leadingWidth)
                                    .frame(width: leadingWidth, alignment: .topLeading)
                                todaySupportingColumn(layout: layout)
                                    .frame(maxWidth: .infinity, alignment: .topLeading)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                                todayPrimaryColumn(containerWidth: layout.insideWidth)
                                todaySupportingColumn(layout: layout)
                            }
                        }
                    }
                }
                .id("week.top")
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .task(id: homeRecommendationRefreshKey) {
            await refreshHomeRecommendation()
        }
        .task(id: homeTodayScheduleRefreshKey) {
            await refreshTodayScheduleCache()
        }
        .task(id: homeCoachProjectionRefreshKey) {
            await refreshTodayCoachProjectionCache()
        }
    }

    private func todayPrimaryColumn(containerWidth: Double) -> some View {
        let projection = displayedCoachProjection
        let presentation = projection.presentation
        return VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            dashboardTopContent(presentation: presentation,
                                history: projection.history,
                                containerWidth: containerWidth)
            if !homeSuppressStarts && presentation.mainRoute != .openOnWatch {
                workoutStartControls
                coachSaysAdditionalActions(presentation: presentation)
            } else if !homeSuppressStarts {
                coachSaysAdditionalActions(presentation: presentation)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func todaySupportingColumn(layout: DashboardLayoutPolicy.Layout) -> some View {
        let presentation = displayedCoachProjection.presentation
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            homeRemainingScheduleSection
            if let skipped = HomeTodaySchedulePresenter.featured(todaySkippedItems()) {
                HomeTodaySkippedScheduleRow(item: skipped) {
                    restoreTodayScheduledWorkout(skipped)
                }
            }
            if presentation.intent == .scheduled,
               recommendationState.recommendation != nil {
                homeRecommendAnotherWorkoutCard
            }
            homeSavedRoutinesRow
            homeWeeklySummaryRow
            HomeWeeklyCompletionStrip(
                weekStart: MondayFirstCalendar.make()
                    .dateInterval(of: .weekOfYear, for: Date())?.start
                    ?? WeeklyStats.weekStart(now: Date()),
                strength: displayedCoachProjection.history.thisWeek.strengthSessions,
                cardio: displayedCoachProjection.history.thisWeek.cardioSessions,
                yoga: displayedCoachProjection.history.thisWeek.yogaSessions,
                completedDayOffsets: cachedCompletedDayOffsets,
                onProgress: { rootTabSelection.wrappedValue = .progress })
            homeHistorySection
            if !homeSuppressStarts {
                YogaHomeEntryCard()
            }
            HomeObservationsBar(dismissedKeysRaw: dismissedObservationKeysRaw,
                                passiveSamples: passiveSamples,
                                onClearAll: clearAllHomeObservations)
            homeFillGapsRow
            homeEasyOptionsRow
            if layout.columns == 1 {
                TodayMuscleCoverageCard(rows: dashboard.volume,
                                        coverage: dashboard.muscleCoverage(
                                            setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal),
                                        setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal) {
                    path.append(HomeRoute.thisWeek)
                }
            } else {
                HomeMuscleMapPairView(
                    dashboard: dashboard,
                    isLoading: !homeActivityReady,
                    muscleHistory: cachedMuscleHistory,
                    unit: settings.unit,
                    setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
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
                withAnimation(reduceMotion ? nil : CadenceMotion.emphasis) { proxy.scrollTo("week.top", anchor: .top) }
            }
            .onChange(of: weekScrollTarget) { _, target in
                guard let target else { return }
                withAnimation(reduceMotion ? nil : CadenceMotion.emphasis) {
                    proxy.scrollTo(target, anchor: .top)
                }
                weekScrollTarget = nil
            }
        }
    }
}
