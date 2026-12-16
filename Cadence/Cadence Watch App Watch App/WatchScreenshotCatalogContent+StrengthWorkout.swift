#if DEBUG
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchScreenshotCatalogContent {
    @ViewBuilder
    func routeStrengthWorkout() -> some View {
        switch screen {
        case .watchStrengthView:
            NavigationStack {
                WatchStrengthView(title: "Upper Strength",
                                  plannedExerciseNames: WatchScreenshotData.strengthExercises,
                                  repLadder: WatchScreenshotData.repLadder,
                                  initialPartnerNames: ["Alex"],
                                  skipsWarmup: true)
            }
        case .watchStrengthControlsPage:
            if let model = fixtures.flowKeypad {
                WatchStrengthControlsPage(model: model, onFinish: { },
                                          onEndNow: { },
                                          plannedDurationSeconds: 3600)
            } else {
                ProgressView()
            }
        case .watchSetKeypadView:
            if let model = fixtures.flowKeypad {
                WatchSetKeypadView(model: model)
            } else {
                ProgressView()
            }
        case .watchRestView:
            if let model = fixtures.flowRest {
                WatchRestView(model: model)
            } else {
                ProgressView()
            }
        case .watchStrengthHomeView:
            if let model = fixtures.flowHome {
                WatchStrengthHomeView(model: model, onSelect: { }, isVisible: true)
            } else {
                ProgressView()
            }
        case .watchHeartPage:
            WatchHeartPage()
        case .watchPartnersView:
            NavigationStack {
                if let model = fixtures.flowPartners {
                    WatchPartnersView(model: model)
                } else {
                    ProgressView()
                }
            }
        case .watchWarmUpView:
            NavigationStack {
                if let model = fixtures.flowWarmup {
                    WatchWarmUpView(model: model)
                } else {
                    ProgressView()
                }
            }
        case .watchCoolDownView:
            NavigationStack {
                if let model = fixtures.flowCooldown {
                    WatchCoolDownView(model: model)
                } else {
                    ProgressView()
                }
            }
        case .watchStrengthSummaryView:
            NavigationStack {
                if let model = fixtures.flowSummary {
                    WatchStrengthSummaryView(model: model, onDismiss: { })
                } else {
                    ProgressView()
                }
            }
        case .watchStrengthReviewView:
            if let model = fixtures.flowReview {
                WatchStrengthReviewView(model: model, onSave: { }, onKeepGoing: { }, onDiscard: { })
            } else {
                ProgressView()
            }
        case .watchAddExerciseView:
            if let model = fixtures.flowAdd {
                WatchAddExerciseView(model: model, mode: .find)
            } else {
                ProgressView()
            }
        case .watchAddExercisePicker:
            NavigationStack {
                WatchAddExercisePicker(
                    existingNames: WatchScreenshotData.strengthExercises,
                    activeWorkingSets: [],
                    onAddCatalog: { entry in .added(name: entry.name) },
                    onAddSuggested: { exercise, _ in .added(name: exercise.name) },
                    onCreateCustom: { name, _ in .added(name: name) },
                    onBack: { },
                    onAdded: { })
            }
        case .watchCustomExerciseForm:
            WatchCustomExerciseForm(name: $customName,
                                    attribution: $customAttribution,
                                    feedback: nil,
                                    onCreate: { },
                                    onBack: { })
        case .watchAddExercisePreview:
            if let entry = fixtures.benchEntry {
                NavigationStack {
                    WatchAddExercisePreview(entry: entry, feedback: nil,
                                            showingDetail: .constant(true),
                                            onBack: { }, onAdd: { })
                }
            } else {
                ProgressView()
            }
        case .watchSuggestedExerciseView:
            if let catalog = fixtures.catalog, let model = fixtures.flowSuggested {
                NavigationStack {
                    WatchSuggestedExerciseView(model: model, catalog: catalog,
                                               onRefreshCatalog: { },
                                               onBack: { }, onAdded: { })
                }
            } else {
                ProgressView()
            }
        case .watchSuggestedExerciseInfoView:
            NavigationStack { WatchSuggestedExerciseInfoView(name: "Bench Press") }
        case .watchRPEPickerSheet:
            WatchRPEPickerSheet { _ in }
        case .watchCitationCard:
            NavigationStack {
                WatchCitationCard(claim: WatchScreenshotData.citationClaim,
                                  citations: WatchScreenshotData.citations)
            }
        case .watchPhaseTimerView:
            NavigationStack {
                WatchPhaseTimerView(title: "Warm-up", tint: .orange, remaining: 245,
                                    isPaused: false, bpm: 124,
                                    centerSystemImage: "chevron.forward.2",
                                    centerAccessibilityLabel: Text("Skip"),
                                    identifierPrefix: "watchWarmup",
                                    centerAccessibilityIdentifier: "watchWarmup.skip",
                                    onPause: { }, onCenter: { }, onAddOneMinute: { })
            }
        default:
            EmptyView()
        }
    }
}
#endif
