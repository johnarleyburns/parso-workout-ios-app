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
                                    .font(.subheadline.weight(.medium))
                                Text(match.localizedDisplayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(isFind ? String(localized: "Add to workout draft")
                                   : ExerciseSelectionPolicy.nearMatchTitle(isBrowse: false)) { pick(match) }
                                .accessibilityIdentifier(isFind ? "find.viewMatch" : "picker.useMatch")
                            .buttonStyle(.bordered).controlSize(.small)
                        }
                    }
                }

                if selectedTab == .recents, trimmedQuery.isEmpty, catalog.isLoaded, catalog.recent.isEmpty {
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
