import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
private enum StrengthAddPreviewTarget: Identifiable {
    case suggested(SuggestedWorkoutExercise, Exercise)
    case exercise(Exercise)
    var id: String {
        switch self {
        case .suggested(let suggestion, _): "suggested:\(suggestion.candidateID)"
        case .exercise(let exercise): "exercise:\(exercise.id.uuidString)"
        }
    }
    var exercise: Exercise {
        switch self {
        case .suggested(_, let exercise): exercise
        case .exercise(let exercise): exercise
        }
    }
}
/// Add exercise sheet (SPEC §4.6 `Add`): search field, BEST FIT card with
/// a chevron, MORE IDEAS, RECENT, and full-catalog search results when the user
/// types. Selecting a row opens exercise details; its bottom action adds the
/// movement and its menu suggests another.
struct StrengthAddExerciseSheet: View {
    let request: SuggestedExerciseRequest?
    let recentNames: [String]
    let exerciseForName: (String) -> Exercise?
    let onAddSuggested: (SuggestedWorkoutExercise) -> Void
    let onAddExercise: (Exercise) -> Void
    let onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var catalogEntries: [ExerciseCatalogEntry] = []
    @State private var catalogByName: [String: ExerciseCatalogEntry] = [:]
    @State private var query = ""
    @State private var best: SuggestedWorkoutExercise? = nil
    @State private var moreIdeas: [SuggestedWorkoutExercise] = []
    @State private var calculating = true
    @State private var loadFailed = false
    @State private var shownIDs: Set<String>
    @State private var preview: StrengthAddPreviewTarget?
    @State private var queue = SuggestAnotherQueue()
    @State private var refilling = false
    @State private var exhausted = false
    @State private var wantsNext = false

    init(request: SuggestedExerciseRequest?,
         recentNames: [String],
         exerciseForName: @escaping (String) -> Exercise?,
         onAddSuggested: @escaping (SuggestedWorkoutExercise) -> Void,
         onAddExercise: @escaping (Exercise) -> Void,
         onClose: @escaping () -> Void) {
        self.request = request
        self.recentNames = recentNames
        self.exerciseForName = exerciseForName
        self.onAddSuggested = onAddSuggested
        self.onAddExercise = onAddExercise
        self.onClose = onClose
        _shownIDs = State(initialValue: request?.excludingCandidateIDs ?? [])
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filteredRecent: [String] {
        guard !trimmedQuery.isEmpty else { return recentNames }
        return recentNames.filter {
            $0.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var filteredIdeas: [SuggestedWorkoutExercise] {
        guard !trimmedQuery.isEmpty else { return moreIdeas }
        return moreIdeas.filter {
            $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var filteredCatalog: [ExerciseCatalogEntry] {
        guard !trimmedQuery.isEmpty else { return [] }
        return Array(catalogEntries.filter {
            $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(30))
    }

    var body: some View {
        StrengthSheetChrome {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(CadenceTheme.textSecondary).accessibilityHidden(true)
                        TextField("Search", text: $query)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("strength.add.search")
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .background(CadenceTheme.card, in: Capsule())
                    CadenceCircleButton(systemImage: "xmark", label: "Close",
                                        accessibilityIdentifier: "strength.add.close") {
                        onClose()
                        dismiss()
                    }
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if trimmedQuery.isEmpty {
                            suggestedContent
                        } else {
                            searchContent
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .task {
            let container = context.container
            let snapshot = await ExerciseCatalogSnapshot.load(from: container)
            guard !Task.isCancelled else { return }
            catalogEntries = snapshot.entries
            catalogByName = Dictionary(snapshot.entries.map {
                ($0.name.lowercased(), $0)
            }, uniquingKeysWith: { first, _ in first })
        }
        .task(id: request?.id) { await loadInitialSuggestions() }
        // One presentation for the whole visit: "Suggest another" swaps the
        // details in place instead of closing and reopening the sheet.
        .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { closePreview() } })) {
            if let target = preview { previewDetails(target) }
        }
        .accessibilityIdentifier("strength.add.sheet")
    }

    private func previewDetails(_ target: StrengthAddPreviewTarget) -> some View {
        NavigationStack {
            ExerciseDetailView(
                exercise: target.exercise,
                actionTitle: String(localized: "Add Exercise"),
                actionSystemImage: "plus",
                onAddToWorkout: {
                    closePreview()
                    switch target {
                    case .suggested(let suggestion, _): onAddSuggested(suggestion)
                    case .exercise(let exercise): onAddExercise(exercise)
                    }
                    dismiss()
                },
                onSuggestAnother: request == nil ? nil : { suggestAnother() },
                canSuggestAnother: !wantsNext && !(exhausted && queue.remaining(in: moreIdeas) == 0))
                .id(target.id)
        }
    }

    /// Back on the Add exercise list; a suggestion still loading must not reopen it.
    private func closePreview() {
        wantsNext = false
        preview = nil
    }

    @ViewBuilder
    private var suggestedContent: some View {
        if calculating {
            ProgressView("Finding a useful next exercise…")
                .frame(maxWidth: .infinity, minHeight: 120)
                .accessibilityIdentifier("suggestExercise.calculating")
        } else if let best {
            bestFitCard(best)
        } else if loadFailed {
            VStack(alignment: .leading, spacing: 8) {
                Text("Couldn't suggest an exercise")
                    .cadenceFont(.bodySemibold)
                Text("Search the exercise list below.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            .cadenceCard()
        }
        if !filteredIdeas.isEmpty {
            Text("MORE IDEAS")
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
            card {
                ForEach(Array(filteredIdeas.enumerated()), id: \.offset) { index, idea in
                    ideaRow(idea)
                    if index < filteredIdeas.count - 1 { Divider() }
                }
            }
        }
        if !filteredRecent.isEmpty {
            Text("RECENT")
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
            card {
                ForEach(Array(filteredRecent.enumerated()), id: \.offset) { index, name in
                    recentRow(name)
                    if index < filteredRecent.count - 1 { Divider() }
                }
            }
        }
    }
    private var searchContent: some View {
        Group {
            if filteredCatalog.isEmpty {
                Text("No exercises found")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                card {
                    ForEach(Array(filteredCatalog.enumerated()), id: \.offset) { index, entry in
                        Button {
                            guard let exercise = ExerciseCatalogSnapshot.exercise(id: entry.id, in: context) else { return }
                            preview = .exercise(exercise)
                        } label: {
                            addRow(entry)
                        }
                        .buttonStyle(.plain)
                        if index < filteredCatalog.count - 1 { Divider() }
                    }
                }
            }
        }
    }

    private func ideaRow(_ idea: SuggestedWorkoutExercise) -> some View {
        Button {
            openPreview(for: idea)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: idea.name.localizedExerciseName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(verbatim: reasonLine(for: idea))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("strength.add.idea.\(idea.candidateID)")
    }

    private func recentRow(_ name: String) -> some View {
        Button {
            if let exercise = resolvedExercise(named: name) {
                preview = .exercise(exercise)
            } else {
                onClose()
                dismiss()
            }
        } label: {
            HStack(spacing: 12) {
                Text(verbatim: name.localizedExerciseName)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("strength.add.recent.\(name)")
    }

    func openPreview(for suggestion: SuggestedWorkoutExercise) {
        guard let exercise = resolvedExercise(named: suggestion.name) else { return }
        queue.markShown(suggestion.candidateID)
        preview = .suggested(suggestion, exercise)
        refillIdeas()
    }

    private func resolvedExercise(named name: String) -> Exercise? {
        if let known = exerciseForName(name) { return known }
        return try? WorkoutRepository.findOrCreateExercise(named: name, in: context)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
    }

    private func loadInitialSuggestions() async {
        guard let request else { return }
        calculating = true
        loadFailed = false
        let input = request.input
        let style = request.style
        let allocated = request.alreadyAllocatedByMuscle
        let priority = request.priorityMuscle
        let excluded = shownIDs.union(request.excludingCandidateIDs)
        let result: [SuggestedWorkoutExercise] = await Task.detached(priority: .userInitiated) {
            let cycler = BestFitSuggestionCycler(excludedCandidateIDs: excluded)
            return cycler.suggestions(input: input, style: style,
                                      alreadyAllocatedByMuscle: allocated,
                                      priorityMuscle: priority, count: 4)
        }.value
        guard !Task.isCancelled else { return }
        calculating = false
        guard let first = result.first else {
            best = nil
            moreIdeas = []
            loadFailed = true
            return
        }
        best = first
        moreIdeas = Array(result.dropFirst())
        for item in result { shownIDs.insert(item.candidateID) }
        if wantsNext { suggestAnother() }
    }

    // MARK: Suggest another

    /// Replaces the details on screen with the next suggestion.
    private func suggestAnother() {
        // Coming from Recent or search, the best fit itself is still unseen.
        if let best, !queue.shownIDs.contains(best.candidateID) {
            wantsNext = false
            openPreview(for: best)
            return
        }
        while let next = queue.next(from: &moreIdeas) {
            guard let exercise = resolvedExercise(named: next.name) else { continue }
            best = next
            preview = .suggested(next, exercise)
            wantsNext = false
            refillIdeas()
            return
        }
        // The next one is still being worked out; show it as soon as it is ready.
        wantsNext = !exhausted
        refillIdeas()
    }

    /// Keeps the next suggestions ready, so "Suggest another" answers at once.
    private func refillIdeas() {
        guard let request, !calculating, !refilling, !exhausted, queue.remaining(in: moreIdeas) < 2 else { return }
        refilling = true
        let input = request.input
        let style = request.style
        let allocated = request.alreadyAllocatedByMuscle
        let priority = request.priorityMuscle
        let excluded = shownIDs.union(request.excludingCandidateIDs)
        Task { @MainActor in
            let ideas = await Task.detached(priority: .userInitiated) {
                BestFitSuggestionCycler(excludedCandidateIDs: excluded)
                    .suggestions(input: input, style: style, alreadyAllocatedByMuscle: allocated,
                                 priorityMuscle: priority, count: 3)
            }.value
            refilling = false
            exhausted = ideas.isEmpty
            moreIdeas.append(contentsOf: ideas)
            for idea in ideas { shownIDs.insert(idea.candidateID) }
            if wantsNext { suggestAnother() }
        }
    }
}
