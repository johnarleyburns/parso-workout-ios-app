#if DEBUG
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchScreenshotCatalogContent {
    @ViewBuilder
    func routeHistory() -> some View {
        switch screen {
        case .watchMyWorkoutDestination:
            if let row = fixtures.myWorkoutRow {
                NavigationStack {
                    WatchMyWorkoutDestination(row: row, pendingCardioCompletions: [])
                }
            } else {
                ProgressView()
            }
        case .watchPlannedWorkoutDetailView:
            if let row = WatchScreenshotData.plannedRow {
                NavigationStack { WatchPlannedWorkoutDetailView(row: row, onStart: { _ in }) }
            } else {
                ProgressView()
            }
        case .watchHistoricalWorkoutSummaryView:
            if let summary = fixtures.historySummary {
                NavigationStack { WatchHistoricalWorkoutSummaryView(summary: summary) }
            } else {
                ProgressView()
            }
        case .watchBasicWorkoutFallbackView:
            if let row = WatchScreenshotData.fallbackRow {
                NavigationStack { WatchBasicWorkoutFallbackView(row: row) }
            } else {
                ProgressView()
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    func routeCardio() -> some View {
        switch screen {
        case .watchCardioSetupView:
            NavigationStack {
                WatchCardioSetupView(kind: .run,
                                     location: $cardioLocation,
                                     lapLength: $cardioLapLength,
                                     unit: settings.unit,
                                     plannedDurationSeconds: 1800,
                                     targetZone: 3,
                                     onStart: { _ in })
            }
        case .watchSwimHelpView:
            WatchSwimHelpView()
        case .watchIntervalPickerView:
            NavigationStack {
                WatchIntervalPickerView(selectedID: "tabata", onSelect: { _ in })
            }
        case .watchIntervalInfoView:
            NavigationStack {
                WatchIntervalInfoView(option: IntervalProtocolCatalog.option(id: "tabata"))
            }
        case .watchIntervalSetupView:
            NavigationStack {
                WatchIntervalSetupView(kind: "hiit",
                                       model: fixtures.intervalSetupModel,
                                       onStart: { _ in })
            }
        case .watchCardioSuggestReviewView:
            NavigationStack { WatchCardioSuggestReviewView(onStart: { _ in }) }
        case .watchCardioSessionView:
            WatchCardioSessionView(kind: .run,
                                   spec: WatchScreenshotData.cardioSpec,
                                   onDone: { })
        case .watchCardioView:
            if let metrics = fixtures.cardioMetrics {
                WatchCardioView(metrics: metrics,
                                kind: .run,
                                spec: WatchScreenshotData.cardioSpec)
            } else {
                ProgressView()
            }
        case .watchCardioControlsView:
            WatchCardioControlsView(isSwim: false, isPaused: false,
                                    automaticallyTracksLaps: false,
                                    onEnd: { }, onPause: { }, onLock: { }, onLap: { })
        case .watchCardioSummaryView:
            if let metrics = fixtures.cardioMetrics, let summary = fixtures.cardioSummary {
                WatchCardioSummaryView(summary: summary, metrics: metrics,
                                       lapText: nil, isSwim: false, onDone: { })
            } else {
                ProgressView()
            }
        case .watchIntervalView:
            WatchIntervalView(plan: .tabata(warmup: 0, cooldown: 0),
                              kind: "HIIT", type: .hiit, spec: nil,
                              onDone: { })
        case .watchIntervalRecoverView:
            WatchIntervalView(plan: .tabata(warmup: 0, cooldown: 0),
                              kind: "HIIT", type: .hiit, spec: nil,
                              initialPhaseSkips: 1, onDone: { })
        case .watchBoxingWorkView:
            WatchIntervalView(plan: WatchScreenshotData.boxingPlan,
                              kind: "Boxing", type: .boxing, spec: nil,
                              onDone: { })
        case .watchBoxingRestView:
            WatchIntervalView(plan: WatchScreenshotData.boxingPlan,
                              kind: "Boxing", type: .boxing, spec: nil,
                              initialPhaseSkips: 1, onDone: { })
        case .watchBoxingNextRoundView:
            WatchIntervalView(plan: WatchScreenshotData.boxingPlan,
                              kind: "Boxing", type: .boxing, spec: nil,
                              initialPhaseSkips: 2, onDone: { })
        default:
            EmptyView()
        }
    }
}
#endif
