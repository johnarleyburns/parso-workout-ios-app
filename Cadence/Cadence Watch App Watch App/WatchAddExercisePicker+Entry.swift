import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Direct search entry helpers for Find Exercise. Split out of the picker so
/// the view stays under the repo's 400-line ceiling.
extension WatchAddExercisePicker {
    func submitSearch() {
        guard !queryTrimmed.isEmpty else { return }
        WatchHaptics.tap()
        scheduleSearch(immediate: true)
    }

    func focusFindEntry() {
        // Present the text/dictation entry as soon as Find Exercise opens.
        // One run-loop hop lets the field enter the hierarchy; no user tap.
        Task { @MainActor in
            await Task.yield()
            isSearchFocused = true
        }
    }
}
