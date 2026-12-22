import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Add exercise sheet (SPEC §4.6 `Add`): search field, BEST FIT card with Add
/// and Another cycling the existing suggestion engine, MORE IDEAS, RECENT, and
/// full-catalog search results when the user types.
struct StrengthAddExerciseSheet: View {
    let request: SuggestedExerciseRequest
    let recentNames: [String]
    let exerciseForName: (String) -> Exercise?
    let onAddSuggested: (SuggestedWorkoutExercise) -> Void
    let onAddExercise: (Exercise) -> Void
    let onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var allExercises: [Exercise]
    @State private var query = ""
    @State private var best: SuggestedWorkoutExercise? = nil
    @State private var moreIdeas: [SuggestedWorkoutExercise] = []
    @State private var calculating = false
    @State private var loadFailed = false
    @State private var shownIDs: Set<String>

    init(request: SuggestedExerciseRequest,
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
        _shownIDs = State(initialValue: request.excludingCandidateIDs)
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

    private var filteredCatalog: [Exercise] {
        guard !trimmedQuery.isEmpty else { return [] }
        return Array(allExercises.filter {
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
        .task { await loadInitialSuggestions() }
        .accessibilityIdentifier("strength.add.sheet")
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
                    ForEach(Array(filteredCatalog.enumerated()), id: \.offset) { index, exercise in
                        Button {
                            onAddExercise(exercise)
                            dismiss()
                        } label: {
                            addRow(exercise)
                        }
                        .buttonStyle(.plain)
                        if index < filteredCatalog.count - 1 { Divider() }
                    }
                }
            }
        }
    }

    private func bestFitCard(_ suggestion: SuggestedWorkoutExercise) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("BEST FIT")
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.strength)
            HStack(spacing: 12) {
                thumbnail(for: suggestion.name)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: suggestion.name.localizedExerciseName)
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: reasonLine(for: suggestion))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 12) {
                Button {
                    onAddSuggested(suggestion)
                    dismiss()
                } label: {
                    Text("Add").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: CadenceTheme.strength,
                    minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .accessibilityIdentifier("strength.add.best.add")
                Button {
                    cycleAnother()
                } label: {
                    Text("Another")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .padding(.horizontal, 18)
                        .frame(minHeight: CadenceTheme.primaryButtonHeight)
                        .background(CadenceTheme.elevated, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("strength.add.best.another")
            }
        }
        .padding(CadenceTheme.cardInset)
        .background(CadenceTheme.strength.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius, style: .continuous)
                .strokeBorder(CadenceTheme.strength.opacity(0.35), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strength.add.bestFit")
    }

    private func ideaRow(_ idea: SuggestedWorkoutExercise) -> some View {
        Button {
            onAddSuggested(idea)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                thumbnail(for: idea.name)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: idea.name.localizedExerciseName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Text(verbatim: reasonLine(for: idea))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.strength).accessibilityHidden(true)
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
            if let exercise = exerciseForName(name) {
                onAddExercise(exercise)
            } else {
                onClose()
            }
            dismiss()
        } label: {
            HStack(spacing: 12) {
                thumbnail(for: name)
                Text(verbatim: name.localizedExerciseName)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.strength).accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("strength.add.recent.\(name)")
    }

    private func addRow(_ exercise: Exercise) -> some View {
        HStack(spacing: 12) {
            ExerciseThumbnail(
                imageName: exercise.imageName,
                exerciseID: exercise.id,
                customPhotoCount: exercise.customPhotoData.count,
                compact: true,
                slotID: "strength.add.search",
                accessibilityIdentifierSuffix: exercise.id.uuidString)
            Text(verbatim: exercise.name.localizedExerciseName)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Spacer(minLength: 0)
            Image(systemName: "plus")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.strength).accessibilityHidden(true)
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }

    private func thumbnail(for name: String) -> some View {
        let exercise = exerciseForName(name)
        return ExerciseThumbnail(
            imageName: exercise?.imageName
                ?? ExerciseLibrary.template(matching: name)?.imageName,
            exerciseID: exercise?.id,
            customPhotoCount: exercise?.customPhotoData.count ?? 0,
            compact: true,
            slotID: "strength.add.card",
            accessibilityIdentifierSuffix: name)
    }

    private func reasonLine(for exercise: SuggestedWorkoutExercise) -> String {
        let top = exercise.contributions.max {
            $0.plannedSetContribution < $1.plannedSetContribution
        }
        let muscle = top?.muscleID
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ") ?? ""
        if !muscle.isEmpty {
            return String(localized: "\(muscle) is behind")
        }
        return String(localized: "\(exercise.plannedSets) sets · \(exercise.repRange.lowerBound)–\(exercise.repRange.upperBound) reps")
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
    }

    private func loadInitialSuggestions() async {
        calculating = true
        loadFailed = false
        let input = request.input
        let style = request.style
        let allocated = request.alreadyAllocatedByMuscle
        let priority = request.priorityMuscle
        let excluded = shownIDs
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
    }

    private func cycleAnother() {
        if !moreIdeas.isEmpty {
            best = moreIdeas.removeFirst()
            return
        }
        guard let current = best else { return }
        shownIDs.insert(current.candidateID)
        calculating = true
        let input = request.input
        let style = request.style
        let allocated = request.alreadyAllocatedByMuscle
        let priority = request.priorityMuscle
        let excluded = shownIDs
        Task { @MainActor in
            let next: SuggestedWorkoutExercise? = await Task.detached(priority: .userInitiated) {
                BestFitSuggestionCycler(excludedCandidateIDs: excluded)
                    .suggestion(input: input, style: style,
                                alreadyAllocatedByMuscle: allocated,
                                priorityMuscle: priority)
            }.value
            guard !Task.isCancelled else { return }
            calculating = false
            if let next {
                best = next
                shownIDs.insert(next.candidateID)
            } else {
                loadFailed = true
                best = nil
            }
        }
    }
}
