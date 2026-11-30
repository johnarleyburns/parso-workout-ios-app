import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct ExercisePickerView: View {
    enum PickAction: Equatable {
        case add, swap, use

        var navigationTitle: String {
            switch self {
            case .add: return String(localized: "Find Exercise")
            case .swap: return String(localized: "Swap Exercise")
            case .use: return String(localized: "Find Exercise")
            }
        }

        var detailActionTitle: String {
            switch self {
            case .add: return "Add"
            case .swap: return String(localized: "Swap")
            case .use: return String(localized: "Use Exercise")
            }
        }
    }

    /// NavigationPath stores only this stable value. The SwiftData exercise is
    /// resolved at the destination boundary so a catalog refresh or history
    /// merge cannot leave a live model embedded in the path.
    enum ExerciseDetailRoute: Hashable {
        case exercise(UUID)
        case draft
    }

    /// Why the picker is open: a modal pick, or Find feeding the planning draft.
    enum Destination: Equatable {
        case picker(action: PickAction)
        case planningDraft
    }

    /// Add/Swap/Use call sites complete a modal picker; Find adds to the
    /// planning draft, with no completion closure and no dismissal.
    enum ExerciseBrowserMode: Equatable {
        case picker(action: PickAction)
        case planningDraft
    }

    enum PickerTab: String, CaseIterable { case browse, recents, popular }

    enum BrowseMode: String, CaseIterable { case byMuscleGroup, byEquipment }

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var appModel
    @Environment(AppSettings.self) var settings
    /// One row, used only to notice catalog changes. The picker used to query
    /// and index all ~900 exercises on the main thread as it opened, and
    /// re-walk them on every redraw (once a second during a live workout).
    @Query(ExerciseCatalogSnapshot.changeSignalDescriptor) var newestExercise: [Exercise]
    @State var query = ""
    /// The catalog and its indexes, built on a background context.
    @State var search = ExercisePickerSearch.empty
    /// The snapshot of everything a query implies — results, exact-match flag and
    /// the "good match" suggestion — recomputed only when the debounced query
    /// changes, never on a redraw (field test 2026-08-19 #4).
    @State var outcome = ExercisePickerSearch.Outcome.empty
    @State var findScope: FindScope = .all
    @State var selectedTab: PickerTab = .browse
    @State var selectedGroup: MuscleGroup?
    @State var selectedEquipment: Equipment?
    @State var browseMode: BrowseMode = .byMuscleGroup
    @State var browseAll = false
    /// Search results narrowed by the active facets; recomputed only when the
    /// outcome or a facet changes, never in `body`.
    @State var searchResults: [ExerciseCatalogEntry] = []
    @State var showCreationSheet = false
    @State var selectedCreationCategory: ExerciseCategory = .other
    @State var selectedCreationMuscles: Set<String> = []
    @State var selectedCreationSecondary: Set<String> = []
    @Namespace var searchTransition
    @State var path: [ExerciseDetailRoute] = []
    @State var draftNames: Set<String> = []
    @State var draftSummary: PlanningDraftSummary?
    @State var planningDraftError: String?
    @State var equipmentRestrictionsPresented = false
    @State var equipmentRestrictionToast = false
    let planningDrafts = PlanningDraftCoordinator.makeStore()
    let mode: ExerciseBrowserMode
    let source: Exercise?
    /// Present only in `.picker` mode; Find has no completion to invoke.
    let completion: ((Exercise) -> Void)?
    var isFind: Bool { mode == .planningDraft }
    var action: PickAction {
        if case .picker(let action) = mode { return action }
        return .use
    }
    var showsPickAction: Bool { !isFind }

    init(action: PickAction = .add, source: Exercise? = nil,
         onPick: @escaping (Exercise) -> Void) {
        self.mode = .picker(action: action)
        self.source = source
        self.completion = onPick
    }

    init(destination: Destination, source: Exercise? = nil,
         onPick: @escaping (Exercise) -> Void = { _ in }) {
        switch destination {
        case .picker(let action):
            self.mode = .picker(action: action)
            self.completion = onPick
        case .planningDraft:
            self.mode = .planningDraft
            self.completion = nil
        }
        self.source = source
    }

    var trimmedQuery: String { outcome.query }

    var catalog: ExerciseCatalogSnapshot { search.catalog }
    var facetIndex: ExerciseFacetIndex<ExerciseCatalogEntry> { catalog.facets }

    var searchedPrimaryGroup: MuscleGroup? {
        ExerciseSearch.primaryMuscleGroup(matching: trimmedQuery)
    }

    var popular: [ExerciseCatalogEntry] { search.popular }

    var filterState: ExerciseBrowseFilterState {
        ExerciseBrowseFilterState(
            tab: { switch selectedTab { case .browse: .browse; case .recents: .recents; case .popular: .popular } }(),
            mode: browseMode == .byMuscleGroup ? .byMuscleGroup : .byEquipment,
            group: selectedGroup, equipment: selectedEquipment)
    }

    func refreshSearchResults() {
        searchResults = filterState.filterSearchResults(outcome.results)
    }

    var filtered: [ExerciseCatalogEntry] {
        if !trimmedQuery.isEmpty { return searchResults }
        switch selectedTab {
        case .recents: return catalog.recent
        case .popular: return browseAll ? catalog.entries : popular
        case .browse:
            switch browseMode {
            case .byMuscleGroup:
                if let group = selectedGroup { return facetIndex.exercises(for: group, equipment: selectedEquipment) }
                return catalog.entries
            case .byEquipment:
                if let eq = selectedEquipment { return facetIndex.exercises(forEquipment: eq, group: selectedGroup) }
                return catalog.entries
            }
        }
    }

    var availableEquipment: [Equipment] {
        switch browseMode {
        case .byMuscleGroup:
            guard let group = selectedGroup else { return [] }
            return facetIndex.equipment(for: group)
        case .byEquipment:
            return Equipment.allCases.filter { !facetIndex.exercises(forEquipment: $0).isEmpty }
                .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        }
    }

    /// Available muscle groups, sorted by their localized display names.
    var availableGroups: [MuscleGroup] {
        switch browseMode {
        case .byMuscleGroup:
            return MuscleGroup.canonicalOrder.filter { !facetIndex.exercises(for: $0).isEmpty }
                .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        case .byEquipment:
            guard let eq = selectedEquipment else { return [] }
            return facetIndex.muscleGroups(forEquipment: eq)
        }
    }

    func primaryFocusLabel(_ ex: ExerciseCatalogEntry) -> String? {
        let group = searchedPrimaryGroup ?? ex.primaryMuscleGroups.first
        guard let group else { return nil }
        let percent = ExerciseSearch.primaryFocusPercent(primaryMuscles: ex.primaryMuscleGroups,
                                                         group: group)
        guard percent > 0 else { return nil }
        return group.displayName + " primary focus " + String(percent) + "%"
    }

    var exactMatchExists: Bool { outcome.exactMatch }

    var bestLibraryMatch: ExerciseCatalogEntry? { outcome.bestMatch }

    var showsGrouped: Bool {
        selectedTab == .browse && trimmedQuery.isEmpty && selectedGroup == nil && selectedEquipment == nil
    }

    var sectionTitle: String {
        if !trimmedQuery.isEmpty {
            let facets = [selectedEquipment?.displayName, selectedGroup?.displayName].compactMap { $0 }
            return facets.isEmpty ? String(localized: "Results")
                : String(localized: "Results") + " · " + facets.joined(separator: " + ")
        }
        switch selectedTab {
        case .recents: return String(localized: "Recent")
        case .popular: return browseAll ? String(localized: "All") : String(localized: "Popular")
        case .browse:
            switch browseMode {
            case .byMuscleGroup:
                if let group = selectedGroup {
                    if let eq = selectedEquipment { return "\(group.displayName)  \(eq.displayName)" }
                    return group.displayName
                }
                return "All"
            case .byEquipment:
                if let eq = selectedEquipment {
                    if let group = selectedGroup { return "\(eq.displayName)  \(group.displayName)" }
                    return eq.displayName
                }
                return "All"
            }
        }
    }

    @ViewBuilder
    var body: some View {
        if action == .swap, let source {
            ExerciseSwapView(source: source, onPick: { completion?($0) })
        } else {
            standardBody
        }
    }

    private var standardBody: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                List {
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
                        // Precomputed with the catalog; it used to be regrouped
                        // and re-sorted on every redraw.
                        ForEach(catalog.categorySections) { section in
                            Section(section.category.displayName) { ForEach(section.entries) { exerciseRow($0) } }
                        }
                    } else {
                        Section(sectionTitle) { ForEach(filtered) { exerciseRow($0) } }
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
                .listStyle(.insetGrouped)
                .listSectionSpacing(.compact)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isFind { draftSummaryBar }
            }
            .navigationTitle(isFind ? String(localized: "Find") : action.navigationTitle)
            .navigationBarTitleDisplayMode(isFind ? .large : .inline)
            .scrollDismissesKeyboard(isFind ? .interactively : .immediately)
            .searchable(text: $query,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search name, muscle, or equipment")
            .navigationDestination(for: ExerciseDetailRoute.self) { routeDestination($0) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
                if !isFind {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.accessibilityIdentifier("picker.cancel")
                    }
                }
            }
        }
        .accessibilityIdentifier(isFind ? "find.root" : "picker.search")
        .task(id: searchLoadKey) {
            let loaded = await ExercisePickerSearch.load(from: context.container)
            search = ExercisePickerSearch(catalog: loaded.catalog.filtering(
                allowedEquipmentIDs: settings.allowedEquipmentIDs))
            if isFind { selectFindScope(findScope) }
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                outcome = search.outcome(for: query)
            }
        }
        .onChange(of: outcome) { _, _ in refreshSearchResults() }
        .onChange(of: selectedEquipment) { _, _ in refreshSearchResults() }
        .onChange(of: selectedGroup) { _, _ in
            refreshSearchResults()
            guard !isFind else { return }
            // Group is the primary filter only by muscle group; in the equipment-first
            // flow it narrows, so the selected equipment must be preserved.
            if ExerciseBrowseFilterPolicy.resetsEquipmentOnGroupChange(
                mode: browseMode == .byMuscleGroup ? .byMuscleGroup : .byEquipment) {
                selectedEquipment = nil
            }
        }
        .onChange(of: selectedTab) { _, newTab in
            guard !isFind else { return }
            if newTab == .browse { selectedEquipment = nil; selectedGroup = nil }
            if newTab != .browse { selectedGroup = nil; selectedEquipment = nil }
        }
        .onChange(of: browseMode) { _, _ in
            if !isFind { selectedEquipment = nil; selectedGroup = nil }
        }
        .task(id: query) {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                outcome = .empty
                return
            }
            try? await Task.sleep(nanoseconds: 120_000_000)
            // Before the catalog loads there is nothing to rank; the load
            // computes the outcome for the current query when it finishes.
            guard !Task.isCancelled, catalog.isLoaded else { return }
            outcome = search.outcome(for: query)
        }
        .sheet(isPresented: $showCreationSheet) { creationSheet }
        .sheet(isPresented: $equipmentRestrictionsPresented,
               onDismiss: { equipmentRestrictionToast = true },
               content: equipmentRestrictionsSheet)
        .equipmentRestrictionToast(isPresented: $equipmentRestrictionToast)
        .onAppear { if isFind { refreshDraftState() } }
        .alert("Couldn't update workout draft", isPresented: Binding(
            get: { planningDraftError != nil },
            set: { if !$0 { planningDraftError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(planningDraftError ?? "") }
    }
}
