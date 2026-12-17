#if DEBUG
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchScreenshotCatalogContent {
    @ViewBuilder
    func routeStrengthSetup() -> some View {
        switch screen {
        case .watchHomeSuggestedStrengthView:
            NavigationStack {
                WatchHomeSuggestedStrengthView(previewLaunch: WatchScreenshotData.suggestedLaunch)
            }
        case .watchStrengthPreview:
            NavigationStack {
                WatchStrengthPreview(launch: fixtures.launch,
                                     citationIDs: WatchScreenshotData.citationIDs)
            }
        case .watchStrengthSessionOnlyView:
            NavigationStack {
                WatchStrengthPreview(launch: WatchScreenshotData.partneredLaunch,
                                     citationIDs: WatchScreenshotData.citationIDs)
            }
        case .watchPreviewRepPicker:
            NavigationStack { WatchPreviewRepPicker(reps: $previewReps) }
        case .watchPreviewPartnerPicker:
            NavigationStack {
                WatchPreviewPartnerPicker(setup: Binding(
                    get: { fixtures.previewSetup },
                    set: { fixtures.previewSetup = $0 }))
            }
        case .watchPreviewRestPicker:
            NavigationStack { WatchPreviewRestPicker(seconds: $previewRestSeconds) }
        case .watchPreviewAddExerciseView:
            NavigationStack {
                WatchPreviewAddExerciseView(
                    existingNames: .constant(WatchScreenshotData.strengthExercises),
                    addedPrescriptions: .constant([String: PlannedExercisePrescription]()))
            }
        case .watchLiftWhyView:
            if let why = WatchScreenshotData.whyPresentation {
                NavigationStack {
                    WatchLiftWhyView(presentation: why,
                                     citationIDs: WatchScreenshotData.citationIDs)
                }
            } else {
                ProgressView()
            }
        case .watchPreviousListView:
            NavigationStack { WatchPreviousListView() }
        case .watchPreviousDetailView:
            if let workout = fixtures.previousWorkout {
                NavigationStack { WatchPreviousDetailView(workout: workout) }
            } else {
                ProgressView()
            }
        default:
            EmptyView()
        }
    }
}
#endif
