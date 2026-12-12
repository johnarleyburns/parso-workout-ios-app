import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExercisePickerView {
    var searchLoadKey: String {
        let stamp = newestExercise.first?.updatedAt.timeIntervalSince1970 ?? 0
        return "\(stamp)|\(settings.excludedEquipmentIDs.sorted().joined(separator: ","))"
    }

    func handleSelectedGroupChange(_ old: MuscleGroup?, _ new: MuscleGroup?) {
        refreshSearchResults()
        guard !isFind else { return }
        // Group is the primary filter only by muscle group; in the equipment-first
        // flow it narrows, so the selected equipment must be preserved.
        if ExerciseBrowseFilterPolicy.resetsEquipmentOnGroupChange(
            mode: browseMode == .byMuscleGroup ? .byMuscleGroup : .byEquipment) {
            selectedEquipment = nil
        }
    }

    func handleSelectedTabChange(_ old: PickerTab, _ new: PickerTab) {
        guard !isFind else { return }
        if new == .browse { selectedEquipment = nil; selectedGroup = nil }
        if new != .browse { selectedGroup = nil; selectedEquipment = nil }
    }

    func handleBrowseModeChange(_ old: BrowseMode, _ new: BrowseMode) {
        if !isFind { selectedEquipment = nil; selectedGroup = nil }
    }

    @ViewBuilder
    var catalogListContent: some View {
                if !catalog.isLoaded {
                    Section {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading exercises…").foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("picker.loading")
                    }
                }
                if showsBrowseControls {
                    browseControls
                }

                if !trimmedQuery.isEmpty && !exactMatchExists {
                    Section {
                        Button { showCreationSheet = true } label: {
                            Label("Create \(query)", systemImage: "plus.circle.fill")
                        }
                        .accessibilityIdentifier("picker.create")
                    }
                }

                if !trimmedQuery.isEmpty, let match = bestLibraryMatch {
                    Section {
                        HStack {
                            Image(systemName: "sparkle.magnifyingglass")
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading) {
                                Text("Found a good match")
                                    .font(CadenceType.bodyMedium)
                                Text(match.localizedDisplayName)
                                    .font(CadenceType.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(isFind ? String(localized: "Add to workout")
                                   : ExerciseSelectionPolicy.nearMatchTitle(isBrowse: false)) { pick(match) }
                                .accessibilityIdentifier(isFind ? "find.viewMatch" : "picker.useMatch")
                            .buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                }

                if usesFindLayout && trimmedQuery.isEmpty && selectedTab == .browse && catalog.isLoaded
                    && selectedGroup == nil && selectedEquipment == nil {
                    forYouSections
                } else if selectedTab == .recents, trimmedQuery.isEmpty, catalog.isLoaded, catalog.recent.isEmpty {
                    Section {
                        ContentUnavailableView("No recent exercises",
                                               systemImage: "clock.arrow.circlepath",
                                               description: Text("Log a workout to see exercises here."))
                    }
                } else if selectedTab == .popular, trimmedQuery.isEmpty, catalog.isLoaded, popular.isEmpty, !browseAll {
                    Section {
                        ContentUnavailableView {
                            Label("No popular exercises", systemImage: "star")
                        } description: {
                            Text("The popular list is empty for this catalog.")
                        } actions: {
                            Button("Browse all exercises") { if isFind { selectFindScope(.all) } else { browseAll = true } }
                        }
                    }
                } else if catalog.isLoaded, filtered.isEmpty, !showsGrouped {
                    Section { noMatchesView }
                } else if showsGrouped {
                    groupedResultsSection
                } else {
                    filteredResultsSection
                    if selectedTab == .popular, !browseAll, trimmedQuery.isEmpty {
                        Section {
                            Button { if isFind { selectFindScope(.all) } else { browseAll = true } } label: {
                                Label("Browse all exercises", systemImage: "square.grid.2x2")
                            }
                            .accessibilityIdentifier("picker.browseAll")
                        }
                    }
                }
    }

    /// Find's default screen: the user's own history first, then the curated
    /// compounds, then the full catalog behind one tap. Alphabetical browse is
    /// still available, just not the first thing a lifter sees.
    @ViewBuilder
    var forYouSections: some View {
        if !forYouRecent.isEmpty {
            Section("Recent") {
                exerciseRows(forYouRecent)
            }
        }
        if !forYouFrequent.isEmpty {
            Section("Frequently trained") {
                exerciseRows(forYouFrequent)
            }
        }
        if !forYouCommon.isEmpty {
            Section("Common lifts") {
                exerciseRows(forYouCommon)
            }
        }
        Section {
            Button {
                showingAllExercises = true
            } label: {
                Label("All exercises (\(catalog.entries.count))", systemImage: "square.grid.2x2")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("find.allExercises")
        }
    }

    private var forYouRecent: [ExerciseCatalogEntry] {
        Array(catalog.recent.prefix(5))
    }

    private var forYouFrequent: [ExerciseCatalogEntry] {
        let excluded = Set(forYouRecent.map(\.id))
        return Array(catalog.frequentlyUsed
            .filter { !excluded.contains($0.id) }
            .prefix(5))
    }

    private var forYouCommon: [ExerciseCatalogEntry] {
        let excluded = Set((forYouRecent + forYouFrequent).map(\.id))
        return Array(catalog.popular
            .filter { !excluded.contains($0.id) }
            .prefix(8))
    }

    var allExercisesSheet: some View {
        NavigationStack {
            List {
                ForEach(catalog.categorySections) { section in
                    Section(section.category.localizedDisplayName) {
                        exerciseRows(section.entries)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("All exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingAllExercises = false }
                        .accessibilityIdentifier("find.allExercises.done")
                }
            }
        }
    }

    @ViewBuilder
    var groupedResultsSection: some View {
        // Precomputed with the catalog; it used to be regrouped
        // and re-sorted on every redraw.
        ForEach(catalog.categorySections) { section in
            Section(section.category.localizedDisplayName) {
                exerciseRows(section.entries)
            }
        }
    }

    @ViewBuilder
    var filteredResultsSection: some View {
        Section(sectionTitle) {
            exerciseRows(filtered)
        }
    }

    /// On iPad the same catalog order becomes two equal columns. The List stays
    /// intact, so search, sections, and dismiss behavior are unchanged.
    @ViewBuilder
    func exerciseRows(_ entries: [ExerciseCatalogEntry]) -> some View {
        let columns = adaptiveColumnCount
        if columns > 1 {
            ForEach(Array(AdaptiveGridLayout.rows(entries, columns: columns).enumerated()),
                    id: \.offset) { _, pair in
                HStack(alignment: .top, spacing: 16) {
                    if pair.count == 2 {
                        exerciseRow(pair[0])
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        exerciseRow(pair[1])
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let only = pair.first {
                        exerciseRow(only)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
            }
        } else {
            ForEach(entries) { entry in
                exerciseRow(entry)
            }
        }
    }

    var equipmentRestrictionsSheet: some View {
        NavigationStack {
            EquipmentRestrictionsView(onDone: {
                equipmentRestrictionsPresented = false
                equipmentRestrictionToast = true
            })
        }
    }
}
