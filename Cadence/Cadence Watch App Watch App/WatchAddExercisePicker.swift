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
    @State private var catalog = ExerciseCatalogSnapshot.empty
    @State var query = ""
    @State private var filter = WatchExerciseFilter()
    @FocusState var isSearchFocused: Bool
    @State private var searchResults: [WatchAddExerciseSearchRow] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?
    @State private var showingCustomExercise = false
    @State private var customName = ""
    @State private var customAttribution = WatchCustomExerciseMuscleAttribution()
    @State private var searchGeneration = 0
    @State var hasSubmittedSearch = false
    @State private var feedback: String?
    @State private var suggestionShell = WatchSuggestedExerciseShell()
    @State private var suggestedExercise: SuggestedWorkoutExercise?
    @State private var suggestedEntry: ExerciseCatalogEntry?

    var body: some View {
        VStack(spacing: 2) {
            if embeddedInPager { pageHeader }
            Group {
                if showingCustomExercise {
                    WatchCustomExerciseForm(
                        name: $customName,
                        attribution: $customAttribution,
                        feedback: feedback,
                        onCreate: { report(onCreateCustom(customName, customAttribution)) },
                        onBack: { showingCustomExercise = false })
                } else if mode == .find && !hasSubmittedSearch {
                    findEntryScreen
                } else {
                    picker
                }
            }
        }
        .navigationTitle(embeddedInPager ? "" : mode.pageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            if !embeddedInPager {
                ToolbarItem(placement: .topBarLeading) {
                    WatchBackButton { onBack() }
                }
                if mode == .find && hasSubmittedSearch {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            hasSubmittedSearch = false
                            focusFindEntry()
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .accessibilityIdentifier("watchAddExercise.editSearch")
                        .accessibilityLabel("Edit search")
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
        .task {
            if embeddedInPager, mode == .find, !hasSubmittedSearch {
                // Give the page transition a beat, then present text entry
                // without a tap. The old one-run-loop yield was too early on
                // watch hardware.
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                focusFindEntry()
            }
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
            catalog = await ExerciseCatalogSnapshot.load(from: context.container, recentLimit: 0)
            if !queryTrimmed.isEmpty {
                scheduleSearch(immediate: true)
            }
        }
        .onChange(of: query) { _, _ in
            scheduleSearch()
        }
        .onChange(of: filter) { _, _ in
            if mode == .find, !queryTrimmed.isEmpty {
                scheduleSearch(immediate: true)
            }
        }
        .onAppear {
            if mode == .find && !hasSubmittedSearch { focusFindEntry() }
        }
        .onDisappear {
            searchTask?.cancel()
            suggestionShell.cancel()
        }
    }

    /// The title is the first thing on the page, not a navigation-bar row that
    /// shifts with the previous page's toolbar.
    private var pageHeader: some View {
        WatchPageHeader(title: LocalizedStringKey(mode.pageTitle)) {
            WatchHeaderButton(systemImage: "chevron.left", label: "Back",
                              identifier: "watch.back") { onBack() }
        } trailing: {
            if mode == .find && hasSubmittedSearch {
                WatchHeaderButton(systemImage: "magnifyingglass", label: "Edit search",
                                  identifier: "watchAddExercise.editSearch") {
                    hasSubmittedSearch = false
                    focusFindEntry()
                }
            } else if mode.showsSuggestAnother {
                WatchHeaderButton(systemImage: "arrow.clockwise", label: "Suggest another",
                                  identifier: "watchAddExercise.another") {
                    WatchHaptics.tap()
                    suggestionShell.suggestAnother(activeNames: existingNames,
                                                   activeWorkingSets: activeWorkingSets)
                }
            }
        }
    }

    private var picker: some View {
        List {
            if let feedback {
                Text(feedback)
                    .font(WatchType.captionBold)
                    .foregroundStyle(.orange)
                    .accessibilityIdentifier("watchAddExercise.feedback")
            }
            if mode == .find {
                WatchExerciseFilterSection(filter: $filter, entries: catalog.entries)
                Text("Matches")
                    .font(WatchType.captionBold)
                    .foregroundStyle(WatchTone.accent)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 2, trailing: 0))
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("watchAddExercise.matchesHeader")
                searchPhaseContent
                if mode.showsCustomExercise { addCustomRow }
            } else {
                coachSuggestionContent
            }
        }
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
                    .font(WatchType.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("watchAddExercise.calculating")
        case .unavailable:
            VStack(alignment: .leading, spacing: 4) {
                Text(WatchSuggestedExerciseShell.unavailableMessage)
                    .font(WatchType.caption)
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
                    .font(WatchType.caption)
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
            Section {
                Button {
                    WatchHaptics.tap()
                    report(onAddSuggested(exercise, entry))
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name.localizedExerciseName)
                            .font(WatchType.body)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(WatchSuggestedExerciseCard.prescriptionText(exercise))
                            .font(WatchType.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(exercise.name.localizedExerciseName))
                .accessibilityHint(Text(LocalizedStringKey(WatchAddExerciseSuggestionPresentation.rowAccessibilityHint)))
                .accessibilityIdentifier(
                    WatchAddExerciseSuggestionPresentation.rowIdentifierPrefix + exercise.candidateID)
            } header: {
                Text(LocalizedStringKey(WatchAddExerciseSuggestionPresentation.sectionTitle))
            }
        }
    }

    private var addCustomRow: some View {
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
        .accessibilityIdentifier("watchAddExercise.custom")
    }

    @ViewBuilder
    private var searchPhaseContent: some View {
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
            .accessibilityIdentifier("watchAddExercise.searching")
        case .noMatches:
            Text("No matches")
                .font(WatchType.caption)
                .foregroundStyle(.secondary)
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
            report(onAddCatalog(ExerciseCatalogEntry(id: row.id, name: row.name)))
        } label: {
            Text(row.displayName)
                .lineLimit(WatchAddExercisePresentation.exerciseNameMaxLines, reservesSpace: true)
                .multilineTextAlignment(.leading)
                .foregroundStyle(WatchTone.accent)
                .frame(maxWidth: .infinity,
                       minHeight: WatchAddExercisePresentation.minimumTouchHeight,
                       alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(WatchAddExercisePresentation.rowAccessibilityLabel(for: row.name))
        .accessibilityHint(WatchAddExercisePresentation.rowAccessibilityHint)
        .accessibilityIdentifier("watchAddExercise.row.\(row.id.uuidString)")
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

    private func report(_ result: WatchExerciseAddResult) {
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
                                              displayName: $0.name.localizedExerciseName)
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
