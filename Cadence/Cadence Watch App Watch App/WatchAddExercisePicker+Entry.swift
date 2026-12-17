import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Search-first entry surface for Find Exercise. Split out of the picker so the
/// view stays under the repo's 400-line ceiling.
extension WatchAddExercisePicker {
    var findEntryScreen: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(WatchTone.accent)
                TextField("Exercise name", text: $query)
                    .focused($isSearchFocused)
                    .defaultFocus($isSearchFocused, true)
                    .submitLabel(.search)
                    .onSubmit(submitSearch)
                    .accessibilityIdentifier("watchAddExercise.search")
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.accentSoft))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(WatchTone.accent, lineWidth: 2))

            Button {
                submitSearch()
            } label: {
                Text("Search")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(WatchPillStyle(kind: .primary))
            .disabled(queryTrimmed.isEmpty)
            .accessibilityIdentifier("watchAddExercise.submitSearch")

            Button {
                WatchHaptics.tap()
                showingFilters = true
            } label: {
                HStack(spacing: 4) {
                    Text("Filters")
                    if filter.isActive {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(WatchTone.accent)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(WatchPillStyle(kind: .secondary))
            .accessibilityIdentifier("watchAddExercise.filters")
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .sheet(isPresented: $showingFilters) {
            NavigationStack {
                List {
                    WatchExerciseFilterSection(filter: $filter, entries: catalog.entries)
                }
                .scrollContentBackground(.hidden)
                .background(WatchTone.canvas.ignoresSafeArea())
                .navigationTitle("Filters")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingFilters = false }
                            .accessibilityIdentifier("watchAddExercise.filters.done")
                    }
                }
            }
        }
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
