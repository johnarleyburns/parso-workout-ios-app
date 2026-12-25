import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchAddExercisePicker {
    var searchFieldRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .watchBodySemibold()
                .foregroundStyle(WatchTone.secondary)
            TextField("Exercise name", text: $query, prompt: Text("Search"))
                .focused($isSearchFocused)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .submitLabel(.search)
                .onSubmit(submitSearch)
                .accessibilityIdentifier("watchAddExercise.search")
            if !query.isEmpty {
                Button {
                    WatchHaptics.tap()
                    query = ""
                    previewEntry = nil
                    focusFindEntry()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(WatchTone.secondary)
                        .frame(minWidth: 32, minHeight: 36)
                }
                .buttonStyle(.watchTap)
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
            WatchTitleSubtitleCard(title: String(localized: "Create exercise"), showsChevron: true)
        }
        .buttonStyle(.watchTap)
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
                    .watchCaption()
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("watchAddExercise.searching")
        case .noMatches:
            Button {
                WatchHaptics.tap()
                filter = WatchExerciseFilter()
                scheduleSearch(immediate: true)
            } label: {
                WatchTitleSubtitleCard(title: String(localized: "Clear filters"), showsChevron: true)
            }
            .buttonStyle(.watchTap)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchAddExercise.noMatches")
        case .matches:
            ForEach(searchResults) { row in
                exerciseButton(row)
            }
        case .empty:
            ForEach(browseEntries) { entry in
                exerciseButton(searchRow(for: entry))
            }
            Button {
                WatchHaptics.tap()
                showingBrowse = true
            } label: {
                WatchTitleSubtitleCard(title: String(localized: "Browse"), subtitle: String(localized: "Frequent · Favorites · Coach's Pick"),
                                       showsChevron: true)
            }
            .buttonStyle(.watchTap)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchAddExercise.browse")
        }
    }

    private var browseEntries: [ExerciseCatalogEntry] {
        if !catalog.recent.isEmpty { return Array(catalog.recent.prefix(2)) }
        return Array(catalog.popular.prefix(2))
    }

    private func searchRow(for entry: ExerciseCatalogEntry) -> WatchAddExerciseSearchRow {
        WatchAddExerciseSearchRow(id: entry.id, name: entry.name,
                                  displayName: entry.name.localizedExerciseName,
                                  subtitle: WatchExerciseMuscleText.primary(for: entry),
                                  entry: entry)
    }

    private func exerciseButton(_ row: WatchAddExerciseSearchRow) -> some View {
        Button {
            WatchHaptics.tap()
            previewShowingDetail = false
            previewEntry = row.entry
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.displayName)
                        .watchBodySemibold()
                        .lineLimit(WatchAddExercisePresentation.exerciseNameMaxLines)
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(WatchTone.primary)
                    let muscle = WatchExerciseMuscleText.primary(for: row.entry)
                    if !muscle.isEmpty {
                        Text(muscle)
                            .watchCaption()
                            .lineLimit(1)
                            .foregroundStyle(WatchTone.accent)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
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
            onAdd: addFromPreview,
            showsInlineHeader: false)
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
