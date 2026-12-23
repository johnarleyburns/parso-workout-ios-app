import SwiftUI
import CadenceCore
import CadenceExerciseImages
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

    /// Find's top-level switch between the exercise catalog and the routine
    /// library. The pills sit above both, so switching modes never changes the
    /// navigation stack or loses the saved-workout summary.
    @ViewBuilder
    var catalogListContent: some View {
        if isFind {
            switch findContent {
            case .exercises:
                exerciseCatalogContent
            case .strengthRoutines:
                routinesListContent
            case .poses:
                yogaPosesListContent
            case .yogaRoutines:
                yogaRoutinesListContent
            }
        } else {
            exerciseCatalogContent
        }
    }

    @ViewBuilder
    var exerciseCatalogContent: some View {
                if !catalog.isLoaded {
                    Section {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading exercises…").foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("picker.loading")
                    }
                }
                if showsBrowseControls {
                    browseControls
                }

                if isFind && catalog.isLoaded && trimmedQuery.isEmpty {
                    Section {
                        Button {
                            creator = .exercise(initialName: "")
                        } label: {
                            Label("New exercise", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity, minHeight: 44,
                                       alignment: .leading)
                        }
                        .accessibilityIdentifier("find.exercise.new")
                    }
                }

                if catalog.isLoaded, trimmedQuery.isEmpty, !photoEntries.isEmpty, action != .swap {
                    Section {
                        HStack {
                            Spacer(minLength: 0)
                            ExpandAllControl(allExpanded: allPhotosExpanded,
                                             identifier: "picker.toggleAllPhotos",
                                             onToggle: toggleAllPhotos)
                        }
                        .listRowInsets(EdgeInsets(top: 1, leading: 16, bottom: 2, trailing: 16))
                        .listRowBackground(Color.clear)
                    }
                }

                if !trimmedQuery.isEmpty && !exactMatchExists {
                    Section {
                        Button { creator = .exercise(initialName: trimmedQuery) } label: {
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
                                    .cadenceFont(.bodyMedium)
                                Text(match.localizedDisplayName)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Spacer()
                            Button(isFind ? String(localized: "View")
                                   : (action == .swap ? String(localized: "Details")
                                                      : ExerciseSelectionPolicy.nearMatchTitle(isBrowse: false))) {
                                if isFind || action == .swap {
                                    path.append(.exercise(match.id))
                                } else {
                                    pick(match)
                                }
                            }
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
                exerciseRows(forYouRecent, expansion: photoExpansion, onToggle: togglePhoto)
            }
        }
        if !forYouFrequent.isEmpty {
            Section("Frequently trained") {
                exerciseRows(forYouFrequent, expansion: photoExpansion, onToggle: togglePhoto)
            }
        }
        if !forYouCommon.isEmpty {
            Section("Common lifts") {
                exerciseRows(forYouCommon, expansion: photoExpansion, onToggle: togglePhoto)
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
                if !allSheetPhotoEntries.isEmpty {
                    Section {
                        HStack {
                            Spacer(minLength: 0)
                            ExpandAllControl(allExpanded: allSheetPhotosExpanded,
                                             identifier: "find.allExercises.toggleAllPhotos",
                                             onToggle: toggleAllSheetPhotos)
                        }
                        .listRowInsets(EdgeInsets(top: 1, leading: 16, bottom: 2, trailing: 16))
                        .listRowBackground(Color.clear)
                    }
                }
                ForEach(catalog.categorySections) { section in
                    Section(section.category.localizedDisplayName) {
                        exerciseRows(section.entries,
                                     expansion: allSheetPhotoExpansion,
                                     onToggle: toggleSheetPhoto)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("All exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { showingAllExercises = false }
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
                exerciseRows(section.entries, expansion: photoExpansion, onToggle: togglePhoto)
            }
        }
    }

    @ViewBuilder
    var filteredResultsSection: some View {
        Section(sectionTitle) {
            exerciseRows(filtered, expansion: photoExpansion, onToggle: togglePhoto)
        }
    }

    /// On iPad the same catalog order becomes two equal columns. The List stays
    /// intact, so search, sections, and dismiss behavior are unchanged.
    @ViewBuilder
    func exerciseRows(_ entries: [ExerciseCatalogEntry],
                      expansion: RowExpansion<UUID>,
                      onToggle: @escaping (UUID) -> Void) -> some View {
        let columns = adaptiveColumnCount
        if columns > 1 {
            ForEach(Array(AdaptiveGridLayout.rows(entries, columns: columns).enumerated()),
                    id: \.offset) { _, pair in
                HStack(alignment: .top, spacing: 16) {
                    if pair.count == 2 {
                        exerciseRow(pair[0], expansion: expansion, onToggle: onToggle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        exerciseRow(pair[1], expansion: expansion, onToggle: onToggle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let only = pair.first {
                        exerciseRow(only, expansion: expansion, onToggle: onToggle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                    }
                }
            }
        } else {
            ForEach(entries) { entry in
                exerciseRow(entry, expansion: expansion, onToggle: onToggle)
            }
        }
    }

    /// Entries currently visible in the main list that have expandable detail:
    /// demonstration photos and/or muscle-group coverage. A row with muscles
    /// but no bundled photo must still expand under Expand all.
    var photoEntries: [ExerciseCatalogEntry] {
        let entries: [ExerciseCatalogEntry]
        if usesFindLayout && trimmedQuery.isEmpty && selectedTab == .browse && catalog.isLoaded
            && selectedGroup == nil && selectedEquipment == nil {
            entries = forYouRecent + forYouFrequent + forYouCommon
        } else if showsGrouped {
            entries = catalog.entries
        } else {
            entries = filtered
        }
        return entries.filter(hasExpandableDetail)
    }

    var allSheetPhotoEntries: [ExerciseCatalogEntry] {
        catalog.entries.filter(hasExpandableDetail)
    }

    var allPhotosExpanded: Bool {
        photoExpansion.isAllExpanded(photoEntries.map(\.id))
    }

    var allSheetPhotosExpanded: Bool {
        allSheetPhotoExpansion.isAllExpanded(allSheetPhotoEntries.map(\.id))
    }

    func hasPhoto(_ entry: ExerciseCatalogEntry) -> Bool {
        if entry.customPhotoCount > 0 { return true }
        guard let imageName = entry.imageName else { return false }
        return ExerciseImageCatalog.hasImages(forImageName: imageName)
    }

    func hasExpandableDetail(_ entry: ExerciseCatalogEntry) -> Bool {
        hasPhoto(entry)
            || !entry.directMuscleGroups.isEmpty
            || !entry.indirectMuscleGroups.isEmpty
    }

    func togglePhoto(_ id: UUID) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            photoExpansion.toggle(id)
        }
    }

    func toggleAllPhotos() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            if allPhotosExpanded {
                photoExpansion.collapseAll()
            } else {
                photoExpansion.expandAll(photoEntries.map(\.id))
            }
        }
    }

    func toggleSheetPhoto(_ id: UUID) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            allSheetPhotoExpansion.toggle(id)
        }
    }

    func toggleAllSheetPhotos() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
            if allSheetPhotosExpanded {
                allSheetPhotoExpansion.collapseAll()
            } else {
                allSheetPhotoExpansion.expandAll(allSheetPhotoEntries.map(\.id))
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
