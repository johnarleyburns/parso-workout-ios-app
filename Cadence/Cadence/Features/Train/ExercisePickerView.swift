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
            case .add: return String(localized: "Add Exercise")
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

        var detailActionSystemImage: String {
            switch self {
            case .add: return "plus"
            case .swap: return "arrow.left.arrow.right"
            case .use: return "checkmark"
            }
        }
    }

    /// NavigationPath stores only this stable value. The SwiftData exercise is
    /// resolved at the destination boundary so a catalog refresh or history
    /// merge cannot leave a live model embedded in the path.
    enum ExerciseDetailRoute: Hashable {
        case exercise(UUID)
        /// Read-only exercise information opened from a routine.
        case exerciseInfo(String)
        case routine(String)
        case customRoutine(UUID)
    }

    /// Why the picker is open: a modal pick, or the Find tab.
    enum Destination: Equatable {
        case picker(action: PickAction)
        case find
    }

    /// Add/Swap/Use call sites complete a modal picker; Find opens read-only
    /// detail and has no completion closure.
    enum ExerciseBrowserMode: Equatable {
        case picker(action: PickAction)
        case find
    }

    enum PickerTab: String, CaseIterable { case browse, recents, popular }

    /// Find's top-level content pill. Exercises keep the existing catalog
    /// browser; Strength Routines show the evidence-annotated library and
    /// saved copies; Poses and Yoga Routines browse the fydb++ catalog and the
    /// owner's saved Yoga routines.
    enum FindContentKind: String, CaseIterable, Hashable {
        case exercises, strengthRoutines, poses, yogaRoutines
    }

    enum BrowseMode: String, CaseIterable { case byMuscleGroup, byEquipment }

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(AppModel.self) var appModel
    @Environment(AppSettings.self) var settings
    @Environment(\.locale) var locale
    @Environment(\.rootTabSelection) var rootTabSelection
    /// One row, used only to notice catalog changes. The picker used to query
    /// and index all ~900 exercises on the main thread as it opened, and
    /// re-walk them on every redraw (once a second during a live workout).
    @Query(ExerciseCatalogSnapshot.changeSignalDescriptor) var newestExercise: [Exercise]
    /// Saved routines are queried here so the Find routine list updates the
    /// moment the editor saves a new copy. Soft-deleted routines stay in the
    /// store for Undo and export, but disappear from Find.
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name) var customRoutines: [CustomRoutine]
    /// Saved Yoga routines for Find's Yoga Routines pill. Soft-deleted rows
    /// stay hidden until Undo restores them.
    @Query(filter: #Predicate<CustomYogaRoutine> { $0.deletedAt == nil },
           sort: \CustomYogaRoutine.name) var customYogaRoutines: [CustomYogaRoutine]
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
    @State var creator: FindCreator?
    @Query(filter: #Predicate<CustomYogaPose> { $0.deletedAt == nil },
           sort: \CustomYogaPose.name) var customYogaPoses: [CustomYogaPose]
    @Namespace var searchTransition
    @State var path: [ExerciseDetailRoute] = []
    @State var equipmentRestrictionsPresented = false
    @State var equipmentRestrictionToast = false
    @State var showingAllExercises = false
    @State var findContent: FindContentKind = .exercises
    @State var findShowsLanding = true
    @State var findRootSearch = ""
    @State var findSettingsPresented = false
    @State var addToWorkoutPlan: EditablePlan?
    @State var yogaCatalog: YogaCatalog?
    @State var yogaPrepared: YogaLibraryPresentation?
    @State var yogaCatalogFailed = false; @State var builtInStrengthRoutineCount: Int?
    @State var yogaEditor: YogaRoutineEditorPresentation?
    @State var yogaPoseInfo: YogaPose?
    @State var yogaPoseExpansion = RowExpansion<String>()
    @State var routineEditor: RoutineEditorPresentation?
    @State var photoExpansion = RowExpansion<UUID>()
    @State var allSheetPhotoExpansion = RowExpansion<UUID>()
    @FocusState var isSearchFocused: Bool
    let mode: ExerciseBrowserMode
    let source: Exercise?
    /// Present only in `.picker` mode; Find has no completion to invoke.
    let completion: ((Exercise) -> Void)?
    /// Find opens with the search field active so the user can type immediately.
    let autoFocusSearch: Bool
    /// Find adds the tapped row immediately instead of opening its detail page.
    let directPick: Bool
    var isFind: Bool { mode == .find }
    /// The live workout's Add Exercise sheet uses Find's landing layout
    /// (large title, recents, frequently trained, common lifts, scoped filter)
    /// while still completing a single add and dismissing. Other modal pickers
    /// keep their compact inline layout.
    var usesFindLayout: Bool {
        if isFind { return true }
        if case .picker(.add) = mode, directPick { return true }
        return false
    }
    var action: PickAction {
        if case .picker(let action) = mode { return action }
        return .use
    }
    var showsPickAction: Bool { !isFind }

    init(action: PickAction = .add, source: Exercise? = nil,
         autoFocusSearch: Bool = false, directPick: Bool = false,
         onPick: @escaping (Exercise) -> Void) {
        self.mode = .picker(action: action)
        self.source = source
        self.completion = onPick
        self.autoFocusSearch = autoFocusSearch
        self.directPick = directPick
    }

    init(destination: Destination, source: Exercise? = nil,
         autoFocusSearch: Bool = false, directPick: Bool = false,
         onPick: @escaping (Exercise) -> Void = { _ in }) {
        switch destination {
        case .picker(let action):
            self.mode = .picker(action: action)
            self.completion = onPick
        case .find:
            self.mode = .find
            self.completion = nil
        }
        self.source = source
        self.autoFocusSearch = autoFocusSearch
        self.directPick = directPick
    }

    var adaptiveColumnCount: Int {
        AdaptiveGridLayout.columnCount(isRegularWidth: horizontalSizeClass == .regular,
                                       isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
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

    var findListBody: some View {
        List {
            catalogListContent
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(.compact)
        .scrollDismissesKeyboard(usesFindLayout ? .interactively : .immediately)
        .searchable(text: $query,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text(isFind ? findSearchPrompt
                                        : String(localized: "Search name, muscle, or equipment")))
        .searchFocused($isSearchFocused)
    }

    private var standardBody: some View {
        NavigationStack(path: $path) {
            standardBodyRoot
        }
        .accessibilityIdentifier(isFind ? "find.root" : "picker.search")
        .task(id: searchLoadKey) {
            let loaded = await ExercisePickerSearch.load(from: context.container)
            let filtered = ExercisePickerSearch(catalog: loaded.catalog.filtering(
                allowedEquipmentIDs: settings.allowedEquipmentIDs))
            search = filtered; let pendingQuery = query
            if usesFindLayout { selectFindScope(findScope) }
            if !pendingQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let computed = await Task.detached(priority: .userInitiated) { filtered.outcome(for: pendingQuery) }.value
                guard !Task.isCancelled, query == pendingQuery else { return }
                outcome = computed
            }
        }
        .onChange(of: outcome) { _, _ in refreshSearchResults() }
        .onChange(of: selectedEquipment) { _, _ in refreshSearchResults() }
        .onChange(of: selectedGroup, handleSelectedGroupChange)
        .onChange(of: selectedTab, handleSelectedTabChange)
        .onChange(of: browseMode, handleBrowseModeChange)
        .task(id: query) {
            let requested = query
            if requested.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                outcome = .empty
                return
            }
            try? await Task.sleep(nanoseconds: 120_000_000)
            // Before the catalog loads there is nothing to rank; the load
            // computes the outcome for the current query when it finishes.
            guard !Task.isCancelled, catalog.isLoaded else { return }
            let currentSearch = search
            let computed = await Task.detached(priority: .userInitiated) { currentSearch.outcome(for: requested) }.value
            guard !Task.isCancelled, query == requested else { return }
            outcome = computed
        }
        .sheet(item: $creator) { findCreatorSheet($0) }
        .sheet(item: $routineEditor) { presentation in
            CustomRoutineEditorView(mode: presentation.mode) { plan in
                routineEditor = nil
                Task { @MainActor in
                    await Task.yield()
                    startRoutinePlan(editablePlan(plan, ladder: nil))
                }
            }
        }
        .sheet(item: $yogaEditor) { presentation in
            if let activeYogaCatalog {
                YogaRoutineBuilderView(mode: presentation.mode, catalog: activeYogaCatalog) {
                    yogaEditor = nil
                }
            }
        }
        .sheet(item: $yogaPoseInfo) { pose in
            YogaPoseInfoView(pose: pose, locale: locale)
        }
        .sheet(isPresented: $showingAllExercises) { allExercisesSheet }
        .sheet(item: $addToWorkoutPlan) { plan in
            NavigationStack {
                WorkoutPlanEditor(plan: plan) { startedPlan in
                    addToWorkoutPlan = nil
                    startRoutinePlan(startedPlan)
                }
            }
        }
        .sheet(isPresented: $equipmentRestrictionsPresented,
               onDismiss: { equipmentRestrictionToast = true }) {
            equipmentRestrictionsSheet
        }
        .equipmentRestrictionToast(isPresented: $equipmentRestrictionToast)
        .onChange(of: findContent) { _, content in
            if content != .exercises {
                isSearchFocused = false
            }
        }
        .task(id: findContent) {
            await loadYogaCatalogIfNeeded()
        }
        .task(id: findShowsLanding) {
            await loadYogaCatalogIfNeeded(); await loadFindRoutineCountIfNeeded()
        }
        .task(id: yogaLibraryInputKey) {
            await prepareYogaLibrary()
        }
        .onAppear {
            if autoFocusSearch { isSearchFocused = true }
        }
        .task {
            guard autoFocusSearch else { return }
            await Task.yield()
            if !Task.isCancelled { isSearchFocused = true }
        }
    }
}
