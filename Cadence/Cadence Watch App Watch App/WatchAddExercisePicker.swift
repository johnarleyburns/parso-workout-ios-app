import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Search-first Add Exercise flow shared by the live workout plan page and the
/// pre-workout Lift preview. The caller decides how an added exercise is stored;
/// this view only owns search, the local suggestion, and feedback.
struct WatchAddExercisePicker: View {
    var mode: WatchAddExerciseMode = .find
    var initialQuery: String = ""
    var initialFilter: WatchExerciseFilter? = nil
    /// True inside the live-workout pager, where the pager hides the system
    /// navigation bar and every page supplies one stable compact header.
    var embeddedInPager: Bool = false
    let existingNames: [String]
    let activeWorkingSets: [WatchSuggestionSet]
    let onAddCatalog: (ExerciseCatalogEntry) -> WatchExerciseAddResult
    let onAddSuggested: (SuggestedWorkoutExercise, ExerciseCatalogEntry) -> WatchExerciseAddResult
    let onCreateCustom: (String, WatchCustomExerciseMuscleAttribution) -> WatchExerciseAddResult
    let onBack: () -> Void
    let onAdded: () -> Void

    @Environment(\.modelContext) private var context
    /// One row, used only to notice catalog changes.
    @Query(ExerciseCatalogSnapshot.changeSignalDescriptor) private var newestExercise: [Exercise]
    @State var catalog = ExerciseCatalogSnapshot.empty
    @State var query = ""
    @FocusState var isSearchFocused: Bool
    @State var searchResults: [WatchAddExerciseSearchRow] = []
    @State var isSearching = false
    @State private var searchTask: Task<Void, Never>?
    @State var showingCustomExercise = false
    @State var customName = ""
    @State private var customAttribution = WatchCustomExerciseMuscleAttribution()
    @State private var searchGeneration = 0
    @State private var didApplyInitialQuery = false
    @State private var didApplyInitialFilter = false
    @State var feedback: String?
    @State var filter = WatchExerciseFilter()
    @State var showingFilters = false
    @State var previewEntry: ExerciseCatalogEntry?
    @State var previewShowingDetail = false
    @State var showingBrowse = false
    @State private var suggestionShell = WatchSuggestedExerciseShell()
    @State private var suggestedExercise: SuggestedWorkoutExercise?
    @State private var suggestedEntry: ExerciseCatalogEntry?

    var body: some View {
        VStack(spacing: 2) {
            if embeddedInPager, previewEntry == nil { pageHeader }
            Group {
                if showingCustomExercise {
                    WatchCustomExerciseForm(
                        name: $customName,
                        attribution: $customAttribution,
                        feedback: feedback,
                        onCreate: { report(onCreateCustom(customName, customAttribution)) },
                        onBack: { showingCustomExercise = false })
                } else if let entry = previewEntry {
                    previewScreen(entry)
                } else {
                    picker
                }
            }
        }
        .watchScreenTitle(pageTitleText, enabled: !embeddedInPager, style: .belowLeadingControl)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            if !embeddedInPager {
                ToolbarItem(placement: .topBarLeading) {
                    WatchBackButton { onBack() }
                }
                if mode == .find {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showingFilters = true
                        } label: {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                        }
                        .accessibilityIdentifier("watchAddExercise.filters")
                        .accessibilityLabel("Filters")
                    }
                } else if mode.showsSuggestAnother {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            WatchHaptics.tap()
                            suggestionShell.suggestAnother(activeNames: existingNames,
                                                           activeWorkingSets: activeWorkingSets)
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .accessibilityIdentifier("watchAddExercise.another")
                        .accessibilityLabel("Suggest another")
                    }
                }
            }
        }
        .sheet(isPresented: $showingBrowse) {
            NavigationStack {
                WatchExerciseBrowseView(catalog: catalog) { entry in
                    showingBrowse = false
                    previewShowingDetail = false
                    previewEntry = entry
                }
            }
        }
        .sheet(isPresented: $showingFilters) {
            NavigationStack {
                List {
                    WatchExerciseFilterSection(filter: $filter, entries: catalog.entries)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(WatchTone.canvas.ignoresSafeArea())
                .watchScreenTitle("Equipment")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingFilters = false }
                            .accessibilityIdentifier("watchAddExercise.filters.done")
                    }
                }
            }
        }
        .task {
            guard mode == .coach else { return }
            suggestionShell.start(activeNames: existingNames,
                                  activeWorkingSets: activeWorkingSets)
        }
        .onChange(of: suggestionShell.session.state, initial: true) { _, _ in
            guard mode == .coach else { return }
            updateSuggestion(suggestionShell.phase)
        }
        .onChange(of: catalog.isLoaded) { _, _ in
            guard mode == .coach else { return }
            updateSuggestion(suggestionShell.phase)
        }
        .onChange(of: existingNames) { _, _ in
            guard mode == .coach else { return }
            updateSuggestion(suggestionShell.phase)
        }
        .task(id: newestExercise.first?.updatedAt) {
            catalog = await ExerciseCatalogSnapshot.load(from: context.container, recentLimit: 8)
            if !didApplyInitialQuery, !initialQuery.isEmpty {
                didApplyInitialQuery = true
                query = initialQuery
            }
            if !didApplyInitialFilter, let initialFilter {
                didApplyInitialFilter = true
                filter = initialFilter
            }
            if !queryTrimmed.isEmpty {
                scheduleSearch(immediate: true)
            }
        }
        .onChange(of: query) { _, _ in
            scheduleSearch()
        }
        .onChange(of: filter) { _, _ in
            if mode == .find { scheduleSearch(immediate: true) }
        }
        .onDisappear {
            searchTask?.cancel()
            suggestionShell.cancel()
        }
    }

    var pageTitleText: String {
        if mode == .find, !queryTrimmed.isEmpty, !isSearching, searchResults.isEmpty {
            return String(localized: "No matches")
        }
        return mode.pageTitle
    }

    /// Find opens directly on search: back arrow + "Find" upper left, and the
    /// focused text/dictation field result list below with no extra entry step.
    @ViewBuilder
    private var pageHeader: some View {
        if mode == .find {
            HStack(spacing: 2) {
                WatchHeaderButton(systemImage: "chevron.left", label: "Back",
                                  identifier: "watch.back") { onBack() }
                Text(pageTitleText)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                WatchHeaderButton(systemImage: "line.3.horizontal.decrease.circle",
                                  label: "Filters",
                                  identifier: "watchAddExercise.filters") {
                    showingFilters = true
                }
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 2)
        } else {
            WatchPageHeader(title: LocalizedStringKey(mode.pageTitle)) {
                WatchHeaderButton(systemImage: "chevron.left", label: "Back",
                                  identifier: "watch.back") { onBack() }
            } trailing: {
                if mode.showsSuggestAnother {
                    WatchHeaderButton(systemImage: "arrow.clockwise", label: "Suggest another",
                                      identifier: "watchAddExercise.another") {
                        WatchHaptics.tap()
                        suggestionShell.suggestAnother(activeNames: existingNames,
                                                       activeWorkingSets: activeWorkingSets)
                    }
                }
            }
        }
    }

    private var picker: some View {
        List {
            if let feedback {
                Text(feedback)
                    .watchCaptionBold()
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("watchAddExercise.feedback")
            }
            if mode == .find {
                searchFieldRow
                searchPhaseContent
                if mode.showsCustomExercise { addCustomRow }
            } else {
                coachSuggestionContent
            }
        }
        .listStyle(.plain)
        .listSectionSpacing(.compact)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private var coachSuggestionContent: some View {
        switch suggestionShell.phase {
        case .ready:
            suggestedExerciseSection
        case .calculating:
            // One row for the spinner, the next row for the full-width label;
            // the old HStack squeezed both into two narrow columns.
            VStack(alignment: .leading, spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Finding an exercise…")
                    .watchCaption()
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("watchAddExercise.calculating")
        case .unavailable:
            VStack(alignment: .leading, spacing: 4) {
                Text(WatchSuggestedExerciseShell.unavailableMessage)
                    .watchCaption()
                    .foregroundStyle(.secondary)
                Button("Try again") {
                    suggestionShell.retry(activeNames: existingNames,
                                          activeWorkingSets: activeWorkingSets)
                }
                .accessibilityIdentifier("watchAddExercise.retry")
            }
        case .noEligibleResult:
            VStack(alignment: .leading, spacing: 4) {
                Text(WatchSuggestedExerciseShell.noResultMessage)
                    .watchCaption()
                    .foregroundStyle(.secondary)
                Button("Try again") {
                    suggestionShell.retry(activeNames: existingNames,
                                          activeWorkingSets: activeWorkingSets)
                }
                .accessibilityIdentifier("watchAddExercise.retry")
            }
        }
    }

    @ViewBuilder
    private var suggestedExerciseSection: some View {
        if let exercise = suggestedExercise, let entry = suggestedEntry {
            VStack(alignment: .leading, spacing: 6) {
                WatchTitleSubtitleCard(
                    title: exercise.name.localizedExerciseName,
                    subtitle: suggestionSubtitle(exercise, entry: entry))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier(
                        WatchAddExerciseSuggestionPresentation.rowIdentifierPrefix + exercise.candidateID)
                Button {
                    WatchHaptics.tap()
                    report(onAddSuggested(exercise, entry))
                } label: {
                    Text("Add to workout").frame(maxWidth: .infinity)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityLabel(Text(exercise.name.localizedExerciseName))
                .accessibilityHint(Text(LocalizedStringKey(WatchAddExerciseSuggestionPresentation.rowAccessibilityHint)))
                Button {
                    WatchHaptics.tap()
                    suggestionShell.suggestAnother(activeNames: existingNames,
                                                   activeWorkingSets: activeWorkingSets)
                } label: {
                    WatchTitleSubtitleCard(title: "Suggest another", showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchAddExercise.another")
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 2, leading: 4, bottom: 2, trailing: 4))
        }
    }

    private func suggestionSubtitle(_ exercise: SuggestedWorkoutExercise,
                                    entry: ExerciseCatalogEntry) -> String {
        let muscles = WatchSuggestedExerciseCard.muscleChips(for: exercise, entry: entry).first
        let range = exercise.repRange
        let reps = range.lowerBound == range.upperBound
            ? String(range.lowerBound)
            : String(localized: "\(range.lowerBound)–\(range.upperBound)")
        let prescription = String(localized: "\(exercise.plannedSets) × \(reps)")
        if let muscles, !muscles.isEmpty { return String(localized: "\(muscles) · \(prescription)") }
        return prescription
    }

    private func updateSuggestion(_ phase: WatchSuggestedExerciseShell.Phase) {
        guard case .ready(let exercise) = phase,
              !WatchExerciseSuggestionGuard.isAlreadyInWorkout(exercise.name, activeNames: existingNames),
              let entry = WatchSuggestedExerciseCard.resolve(exercise, in: catalog) else {
            suggestedExercise = nil
            suggestedEntry = nil
            return
        }
        suggestedExercise = exercise
        suggestedEntry = entry
    }

    func report(_ result: WatchExerciseAddResult) {
        let outcome = WatchExerciseAddPresenter.outcome(for: result)
        switch outcome.feedback {
        case .success: WatchHaptics.success()
        case .failure: WatchHaptics.failure()
        }
        if outcome.returnsToPlan {
            feedback = nil
            onAdded()
        } else {
            feedback = outcome.message
            AccessibilityNotification.Announcement(outcome.message).post()
        }
    }

    func scheduleSearch(immediate: Bool = false) {
        searchGeneration &+= 1
        let generation = searchGeneration
        searchTask?.cancel()
        let trimmed = queryTrimmed
        guard !trimmed.isEmpty else {
            isSearching = false
            searchResults = []
            return
        }

        isSearching = true
        searchResults = []
        guard catalog.isLoaded else { return }
        let snapshot = catalog
        let activeFilter = filter
        searchTask = Task { @MainActor in
            if !immediate {
                try? await Task.sleep(for: .milliseconds(120))
            }
            guard !Task.isCancelled else { return }
            let matches = await Task.detached(priority: .userInitiated) {
                activeFilter.apply(to: snapshot.search(trimmed, limit: WatchExerciseSearchPresenter.resultLimit)).map {
                    WatchAddExerciseSearchRow(id: $0.id, name: $0.name,
                                              displayName: $0.name.localizedExerciseName,
                                              subtitle: WatchExerciseSubtitlePresenter.text(for: $0),
                                              entry: $0)
                }
            }.value
            guard !Task.isCancelled,
                  WatchExerciseAddPresenter.acceptsSearchResults(
                    generation: generation, current: searchGeneration,
                    searchedQuery: trimmed, currentQuery: query) else { return }
            searchResults = matches
            isSearching = false
        }
    }

    var queryTrimmed: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

}
