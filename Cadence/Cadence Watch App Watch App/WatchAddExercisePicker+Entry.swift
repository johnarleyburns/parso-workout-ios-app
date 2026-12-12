import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Search-first entry surface for Find Exercise. Split out of the picker so the
/// view stays under the repo's 400-line ceiling.
extension WatchAddExercisePicker {
    var findEntryScreen: some View {
        VStack(spacing: 8) {
            TextField("Exercise name", text: $query)
                .focused($isSearchFocused)
                .defaultFocus($isSearchFocused, true)
                .submitLabel(.search)
                .onSubmit(submitSearch)
                .accessibilityIdentifier("watchAddExercise.search")
            Button {
                submitSearch()
            } label: {
                Label("Search", systemImage: "magnifyingglass")
                    .font(WatchType.captionBold)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(WatchTone.accent)
            .disabled(queryTrimmed.isEmpty)
            .accessibilityIdentifier("watchAddExercise.submitSearch")
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    func submitSearch() {
        guard !queryTrimmed.isEmpty else { return }
        WatchHaptics.tap()
        isSearchFocused = false
        hasSubmittedSearch = true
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
