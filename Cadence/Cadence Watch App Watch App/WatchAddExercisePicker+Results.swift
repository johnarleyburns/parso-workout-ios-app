import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchAddExercisePicker {
    var searchFieldRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.secondary)
            TextField("Exercise name", text: $query)
                .focused($isSearchFocused)
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.primary)
                .submitLabel(.search)
                .onSubmit(submitSearch)
                .accessibilityIdentifier("watchAddExercise.search")
            if !query.isEmpty {
                Button {
                    WatchHaptics.tap()
                    query = ""
                    hasSubmittedSearch = false
                    previewEntry = nil
                    focusFindEntry()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(WatchTone.secondary)
                        .frame(minWidth: 32, minHeight: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
                .accessibilityIdentifier("watchAddExercise.clearSearch")
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 48)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 2, leading: 4, bottom: 4, trailing: 4))
    }

    var addCustomRow: some View {
        Button {
            WatchHaptics.tap()
            customName = queryTrimmed
            showingCustomExercise = true
        } label: {
            Label(LocalizedStringKey(WatchAddExerciseSuggestionPresentation.customRowTitle),
                  systemImage: "plus.circle")
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityIdentifier("watchAddExercise.custom")
    }

    @ViewBuilder
    var searchPhaseContent: some View {
        switch WatchExerciseSearchPresenter.phase(query: query,
                                                  isSearching: isSearching,
                                                  resultCount: searchResults.count) {
        case .searching:
            HStack {
                ProgressView().controlSize(.mini)
                Text("Searching")
                    .font(WatchType.caption)
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("watchAddExercise.searching")
        case .noMatches:
            Text("No matches")
                .font(WatchType.caption)
                .foregroundStyle(.secondary)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("watchAddExercise.noMatches")
        case .matches:
            ForEach(searchResults) { row in
                exerciseButton(row)
            }
        case .empty:
            EmptyView()
        }
    }

    private func exerciseButton(_ row: WatchAddExerciseSearchRow) -> some View {
        Button {
            WatchHaptics.tap()
            previewShowingDetail = false
            previewEntry = row.entry
        } label: {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.displayName)
                        .font(WatchType.bodySemibold)
                        .lineLimit(WatchAddExercisePresentation.exerciseNameMaxLines)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(WatchTone.primary)
                    if !row.subtitle.isEmpty {
                        Text(row.subtitle)
                            .font(WatchType.caption)
                            .lineLimit(1)
                            .foregroundStyle(WatchTone.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityLabel(WatchAddExercisePresentation.rowAccessibilityLabel(for: row.name))
        .accessibilityHint(WatchAddExercisePresentation.rowAccessibilityHint)
        .accessibilityIdentifier("watchAddExercise.row.\(row.id.uuidString)")
    }

    @ViewBuilder
    func previewScreen(_ entry: ExerciseCatalogEntry) -> some View {
        WatchAddExercisePreview(
            entry: entry,
            feedback: feedback,
            showingDetail: $previewShowingDetail,
            onBack: { previewEntry = nil },
            onAdd: addFromPreview)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func addFromPreview() {
        guard let entry = previewEntry else { return }
        let result = onAddCatalog(entry)
        report(result)
        if case .added = result { previewEntry = nil }
    }
}
