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
                        onSettings: { path.append(HomeRoute.settings) })
                    todayPrimaryColumn
                }
                .id("week.top")
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                .padding(.horizontal, CGFloat(layout.pagePadding) + CadenceTheme.rowTextGap)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            // The scroll view reaches the page edges and the margin is inside
            // it, so the scroll bar runs beside the cards instead of over them.
            .padding(.horizontal, -CGFloat(layout.pagePadding))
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

    private var todayPrimaryColumn: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            // Date and conditions stay above the recommendation. Do not remove.
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                homeConditionsRow
                homeTodayScheduleOrRecommendationContent
            }
            if !homeSuppressStarts {
                VStack(alignment: .leading, spacing: 0) {
                    HomeRecentSection(
                        refreshKey: .init(day: Calendar.current.startOfDay(for: Date()),
                                          history: homeHistorySnapshot), onOpen: openRecent)
                    workoutStartControls
                }
            }
            // What is finished closes the page; what comes next stays on top.
            HomeDoneTodaySection(
                refreshKey: .init(day: Calendar.current.startOfDay(for: Date()),
                                  history: homeHistorySnapshot)) { item in
                switch item.kind {
                case .strength: path.append(HistorySummaryRoute.strength(item.id))
                case .cardio: path.append(HistorySummaryRoute.cardio(item.id))
                case .mindfulness: path.append(HistorySummaryRoute.yoga(item.id))
                }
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
