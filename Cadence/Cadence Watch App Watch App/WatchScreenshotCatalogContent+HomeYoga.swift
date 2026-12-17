#if DEBUG
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchScreenshotCatalogContent {
    @ViewBuilder
    func routeHome() -> some View {
        switch screen {
        case .watchRootView:
            EmptyView()
        case .watchWeekView:
            NavigationStack {
                WatchWeekView(summary: WatchScreenshotData.weekSummary,
                              currentWeekKey: WatchWorkoutManager.currentWeekKey())
            }
        case .watchMuscleCoverageView:
            NavigationStack {
                WatchMuscleCoverageView(summary: WatchScreenshotData.weekSummary)
            }
        case .watchMyWorkoutsView:
            NavigationStack {
                WatchMyWorkoutsView(plan: WatchScreenshotData.todayPlan,
                                    pendingCardioCompletions: [],
                                    cardioHistoryRevision: 0,
                                    distanceUnit: settings.distanceUnit,
                                    isActive: true,
                                    onStartSentCardio: { _ in })
            }
        case .watchSettingsView:
            NavigationStack { WatchSettingsView() }
        case .hrSettingsView:
            NavigationStack { HRSettingsView() }
        case .liveHRView:
            NavigationStack { LiveHRView() }
        case .watchUnitsView:
            NavigationStack { WatchUnitsView(appSettings: settings) }
        case .watchAboutView:
            NavigationStack { WatchAboutView() }
        case .watchAllCardioPicker:
            WatchAllCardioPicker { _ in }
        case .watchCardioPickerView:
            NavigationStack {
                WatchCardioPickerView(types: CardioType.allCases,
                                      destination: { _ in AnyView(Text("Setup")) },
                                      onSuggest: { _ in })
            }
        case .watchHealthAuthorizationView:
            WatchHealthAuthorizationView()
        case .watchPhoneWorkoutView:
            WatchPhoneWorkoutView()
        case .watchStoreRecoveryView:
            WatchStoreRecoveryView(bootstrap: fixtures.storeBootstrap,
                                   watchManager: manager)
        case .watchQuickCardioStartView:
            WatchQuickCardioStartView { nil }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    func routeYoga() -> some View {
        switch screen {
        case .watchYogaHomeView:
            NavigationStack {
                WatchYogaHomeView(previewCustomPlans: [fixtures.yogaPlan],
                                  previewPlans: [WatchScreenshotData.yogaSunrisePlan,
                                                 WatchScreenshotData.yogaChairPlan])
            }
        case .watchYogaRoutineDetailView:
            NavigationStack { WatchYogaRoutineDetailView(plan: fixtures.yogaPlan) }
        case .watchYogaRoutinePlayerView:
            NavigationStack { WatchYogaRoutinePlayerView(plan: fixtures.yogaPlan) }
        case .watchYogaPausedView:
            NavigationStack {
                WatchYogaRoutinePlayerView(plan: fixtures.yogaPlan,
                                           initialStepIndex: 1,
                                           initialPaused: true,
                                           initialRemaining: 38)
            }
        case .watchYogaSummaryView:
            NavigationStack {
                WatchYogaSummaryView(plan: fixtures.yogaPlan,
                                     practiceSeconds: 120,
                                     completedSteps: 2,
                                     onDone: { })
            }
        default:
            EmptyView()
        }
    }
}
#endif
