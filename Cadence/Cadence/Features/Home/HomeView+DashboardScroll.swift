import SwiftUI
import UIKit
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
            if surface != .today {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                        .accessibilityIdentifier("weekSurface.done")
                }
            }
        }
    }

    /// P054 Today, simplified: one scrolling column with the recommendation
    /// and weather, then only the two primary activities (Strength and
    /// Cardio). Every removed destination stays reachable from the header
    /// overflow menu, Calendar, or Progress.
    private var todayDashboardContent: some View {
        CadenceAdaptivePage { layout in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    TodayScreenHeader(
                        supporterBadge: HomeHeaderPresentation(
                            isSupporter: contributions.store.isSupporter,
                            showSupporterBadge: settings.showSupporterBadge).supporterBadge,
                        onSupporterTap: {
                            UIAccessibility.post(
                                notification: .announcement,
                                argument: String(localized: "Thank you for supporting us"))
                            supporterThanksPresented = true
                        },
                        onSettings: { path.append(HomeRoute.settings) },
                        onRoutines: startStrengthRoutines,
                        onYoga: { yogaHomePresented = true },
                        onSavedWorkouts: { path.append(HomeRoute.savedWorkouts) },
                        onThisWeek: { rootTabSelection.wrappedValue = .progress },
                        onFillGaps: { fillGapsPresented = true },
                        onEasyOptions: { recoveryOptionsPresented = true })
                    todayPrimaryColumn(containerWidth: layout.insideWidth)
                }
                .id("week.top")
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .alert("Thank you for supporting us", isPresented: $supporterThanksPresented) {
            Button("OK", role: .cancel) {}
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
