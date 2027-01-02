import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

private enum SingleExerciseSuggestionState {
    case calculating
    case ready(SuggestedWorkoutExercise)
    case failed(String)
}

/// The one-movement version of the suggested-workout surface. It deliberately
/// has one calculation path for plan editing and live workouts, so a movement
/// added in either place respects the same exclusions and allocation math.
struct SuggestExerciseView: View {
    let request: SuggestedExerciseRequest
    let exerciseForName: (String) -> Exercise?
    let onAdd: ((SuggestedWorkoutExercise) -> Void)?
    /// Opens the full catalog picker. This is the old "Add Exercise" action,
    /// now secondary to the suggestion that names this screen.
    var onFindExercise: (() -> Void)? = nil
    let title: String

    init(request: SuggestedExerciseRequest,
         exerciseForName: @escaping (String) -> Exercise?,
         onAdd: ((SuggestedWorkoutExercise) -> Void)?,
         onFindExercise: (() -> Void)? = nil,
         title: String = String(localized: "Add Exercise")) {
        self.request = request
        self.exerciseForName = exerciseForName
        self.onAdd = onAdd
        self.onFindExercise = onFindExercise
        self.title = title
    }

    @Environment(\.dismiss) private var dismiss
    @State private var state: SingleExerciseSuggestionState = .calculating
    @State private var excludedCandidateIDs: Set<String> = []
    @State private var exclusionExercise: Exercise?

    var body: some View {
        NavigationStack {
            Group {
                switch state {
                case .calculating:
                    ProgressView("Finding a useful next exercise…")
                        .accessibilityIdentifier("suggestExercise.calculating")
                case .ready(let exercise):
                    result(exercise)
                case .failed(let message):
                    ContentUnavailableView("Couldn't suggest an exercise",
                                           systemImage: "dumbbell",
                                           description: Text(message))
                    Button("Try again") { Task { await calculate() } }
                        .accessibilityIdentifier("suggestExercise.retry")
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                        .accessibilityIdentifier("suggestExercise.close")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if let onFindExercise {
                        Button {
                            dismiss()
                            onFindExercise()
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .accessibilityIdentifier("suggestExercise.findExercise")
                        .accessibilityLabel("Find Exercise")
                    }
                    if let exercise = currentExercise {
                        Button {
                            excludedCandidateIDs.insert(exercise.candidateID)
                            Task { await calculate() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .accessibilityIdentifier("suggestExercise.another")
                        .accessibilityLabel("Suggest Another")
                    }
                }
            }
        }
        .task { await calculate() }
        .sheet(item: $exclusionExercise) { exercise in
            ExerciseSuggestionExclusionSheet(exercise: exercise, onExcluded: {
                exclusionExercise = nil
                Task { await calculate() }
            })
        }
    }

    private var currentExercise: SuggestedWorkoutExercise? {
        if case .ready(let exercise) = state { return exercise }
        return nil
    }

    private func calculate() async {
        state = .calculating
        await Task.yield()
        guard !Task.isCancelled else { return }
        let input = request.input
        let style = request.style
        let allocated = request.alreadyAllocatedByMuscle
        let excluded = request.excludingCandidateIDs.union(excludedCandidateIDs)
        let result = await Task.detached(priority: .userInitiated) {
            SuggestedWorkoutGenerator.suggestSingleExercise(
                input: input,
                style: style,
                alreadyAllocatedByMuscle: allocated,
                excludingCandidateIDs: excluded,
                allowPersonalizedFallback: style == .personalized,
                priorityMuscle: request.priorityMuscle)
        }.value
        guard !Task.isCancelled else { return }
        if let result {
            state = .ready(result)
        } else {
            state = .failed(String(localized: "No eligible movement remains after applying your workout, style, and suggestion preferences."))
        }
    }

    private func result(_ exercise: SuggestedWorkoutExercise) -> some View {
        let info = exerciseForName(exercise.name)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 10) {
                    ExerciseThumbnail(
                        imageName: info?.imageName
                            ?? ExerciseLibrary.template(matching: exercise.name)?.imageName,
                        exerciseID: info?.id,
                        customPhotoCount: info?.customPhotoData.count ?? 0,
                        slotID: "suggest",
                        accessibilityIdentifierSuffix: exercise.name)
                    Text(exercise.name.localizedExerciseName).cadenceFont(.title)
                    Spacer()
                    Group {
                        NavigationLink {
                            SuggestedExerciseInfoView(name: exercise.name, initial: exerciseForName(exercise.name))
                        } label: {
                            Image(systemName: "info.circle")
                                .cadenceFont(.title)
                                .foregroundStyle(.tint)
                        }
                        .accessibilityIdentifier("suggestExercise.info")
                        .accessibilityLabel("Exercise details")
                    }
                }
                Text("\(exercise.plannedSets) sets · \(exercise.repRange.lowerBound)–\(exercise.repRange.upperBound) reps")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                DisclosureGroup("Why this exercise?") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(selectionSummary(for: exercise))
                        Text(singleExerciseWhy(exercise))
                        Text(singleExerciseSetRepWhy(exercise))
                    }
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                }
                .cadenceFont(.bodySemibold)
                .tint(CadenceTheme.link)
                .accessibilityIdentifier("suggestExercise.rationale")
                if !exercise.contributions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Primary focus").cadenceFont(.bodySemibold)
                        ForEach(exercise.contributions, id: \.muscleID) { contribution in
                            HStack {
                                Text(displayName(contribution.muscleID))
                                Spacer()
                                Text("\(Int(contribution.weight * 100))%")
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            .cadenceFont(.body)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cadenceCard()
                }
                if let onAdd {
                    CadenceActionButton(title: String(localized: "Add to Workout"), systemImage: "plus.circle.fill") {
                        onAdd(exercise)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("suggestExercise.add")
                }
                if let info = exerciseForName(exercise.name) {
                    Button(role: .destructive) { exclusionExercise = info } label: {
                        Label("Don't suggest this exercise", systemImage: "hand.raised")
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
                    .accessibilityIdentifier("suggestExercise.exclude")
                }
            }
            .padding()
        }
        .accessibilityIdentifier("suggestExercise.result")
    }

    private func displayName(_ id: String) -> String {
        id.replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")
    }

    private func singleExerciseWhy(_ exercise: SuggestedWorkoutExercise) -> String {
        let contributions = exercise.contributions.map {
            $0.weight >= VolumeCredit.direct
                ? String(localized: "\(displayName($0.muscleID)) (direct, \(format($0.plannedSetContribution)) credited sets)")
                : String(localized: "\(displayName($0.muscleID)) (indirect, \(format($0.plannedSetContribution)) credited sets)")
        }.joined(separator: ", ")
        let priority = request.priorityMuscle.map {
            String(localized: "\($0.displayName) is the requested priority, with other open muscle gaps included when the movement covers them")
        } ?? "the movement closes the largest remaining muscle gaps"
        return String(localized: "\(exercise.name) was selected because it closes the remaining allocation for \(contributions). It is an eligible \(request.style.displayName.lowercased()) movement; the solver prioritizes \(priority), then compound coverage and style fit.")
    }

    private func selectionSummary(for exercise: SuggestedWorkoutExercise) -> String {
        if let priority = request.priorityMuscle {
            let covered = exercise.contributions.contains { $0.muscleID == priority.rawValue }
            let suffix = covered
                ? " It also covers other open muscle gaps where possible."
                : " No eligible movement currently covers that muscle and another open gap."
            return String(localized: "Prioritized for your \(priority.displayName) gap in a general workout.\(suffix)")
        }
        return String(localized: "Selected for your \(request.style.displayName.lowercased()) workout using the remaining allocation in this workout.")
    }

    private func singleExerciseSetRepWhy(_ exercise: SuggestedWorkoutExercise) -> String {
        String(localized: "The prescription is \(exercise.plannedSets) sets × \(rangeText(exercise.repRange)) reps: sets follow the bounded preference for this workout, while \(request.input.trainingGoal.displayName.lowercased()) selects the rep range.")
    }

    private func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private func rangeText(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound
            ? String(range.lowerBound)
            : "\(range.lowerBound)–\(range.upperBound)"
    }
}
