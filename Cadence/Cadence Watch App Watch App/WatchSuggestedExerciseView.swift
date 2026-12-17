import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch "Suggest exercise". The workout changes only when the user confirms
/// Add in the native dialog; Details, Suggest another and Cancel never add.
struct WatchSuggestedExerciseView: View {
    let model: WatchStrengthFlowModel
    let catalog: ExerciseCatalogSnapshot
    let onRefreshCatalog: () -> Void
    let onBack: () -> Void
    let onAdded: () -> Void
    @State private var shell = WatchSuggestedExerciseShell()
    @State private var confirmation = WatchAddConfirmation()
    @State private var showingDetails = false
    @State private var showingDetail = false

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(WatchTone.canvas.ignoresSafeArea())
            .navigationTitle("")
            .task { shell.start(activeNames: activeNames, activeWorkingSets: activeSets) }
            .modifier(WatchAddConfirmationModifier(
                confirmation: $confirmation,
                onAdd: performConfirmedAdd,
                onViewWorkout: { model.goBackToHome() },
                onRefresh: {
                    confirmation.dismissOutcome()
                    onRefreshCatalog()
                }))
            .onDisappear { shell.cancel() }
    }

    @ViewBuilder private var content: some View {
        switch shell.phase {
        case .calculating:
            ProgressView(WatchSuggestedExerciseShell.calculatingTitle)
                .accessibilityIdentifier("watchSuggest.calculating")
        case .unavailable:
            messageView(WatchSuggestedExerciseShell.unavailableMessage, retry: true,
                        id: "watchSuggest.unavailable")
        case .noEligibleResult:
            messageView(WatchSuggestedExerciseShell.noResultMessage, retry: false,
                        id: "watchSuggest.noResult")
        case .ready(let exercise):
            readyCard(exercise)
        }
    }

    @ViewBuilder private func readyCard(_ exercise: SuggestedWorkoutExercise) -> some View {
        let entry = WatchSuggestedExerciseCard.resolve(exercise, in: catalog)
        if showingDetails, let entry {
            WatchAddExercisePreview(entry: entry, feedback: nil, showingDetail: $showingDetail,
                                    onBack: { showingDetails = false },
                                    onAdd: { requestAdd(exercise, entry) })
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    WatchTitleSubtitleCard(
                        title: exercise.name.localizedExerciseName,
                        subtitle: suggestionSubtitle(exercise, entry: entry),
                        icon: "sparkles",
                        iconColor: WatchTone.accent,
                        fill: WatchTone.surface)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(exercise.name.localizedExerciseName))
                        .accessibilityIdentifier("watchSuggest.name")
                    Text(WatchSuggestedExerciseCard.prescriptionText(exercise))
                        .font(WatchType.caption)
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchSuggest.prescription")
                    if entry == nil {
                        Text(WatchSuggestedExerciseCard.unavailableMessage)
                            .font(WatchType.captionBold)
                            .foregroundStyle(WatchTone.attention)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("watchSuggest.catalogUnavailable")
                        Button {
                            WatchHaptics.tap()
                            onRefreshCatalog()
                        } label: {
                            Text("Refresh")
                        }
                        .buttonStyle(WatchPillStyle(kind: .secondary))
                        .accessibilityIdentifier("watchSuggest.refresh")
                    }
                    Button {
                        if let entry { requestAdd(exercise, entry) }
                    } label: {
                        Text("Add to workout").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .disabled(entry == nil)
                    .accessibilityIdentifier("watchSuggest.add")
                    Button {
                        WatchHaptics.tap()
                        shell.suggestAnother(activeNames: activeNames, activeWorkingSets: activeSets)
                    } label: {
                        WatchTitleSubtitleCard(title: "Suggest another", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchSuggest.another")
                    NavigationLink {
                        WatchSuggestedExerciseInfoView(name: exercise.name)
                    } label: {
                        WatchTitleSubtitleCard(title: "Details", showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchSuggest.details")
                    Button(role: .cancel) {
                        WatchHaptics.tap()
                        onBack()
                    } label: {
                        Text("Cancel").frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchSuggest.cancel")
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            }
            .accessibilityIdentifier("watchSuggest.ready")
        }
    }

    private func suggestionSubtitle(_ exercise: SuggestedWorkoutExercise,
                                    entry: ExerciseCatalogEntry?) -> String {
        let muscle = entry.flatMap { WatchExerciseMuscleText.primary(for: $0) }
        let range = exercise.repRange
        let reps = range.lowerBound == range.upperBound
            ? "\(range.lowerBound)" : "\(range.lowerBound)–\(range.upperBound)"
        let prescription = "\(exercise.plannedSets) × \(reps)"
        if let muscle, !muscle.isEmpty { return "\(muscle) · \(prescription)" }
        return prescription
    }

    private func requestAdd(_ exercise: SuggestedWorkoutExercise, _ entry: ExerciseCatalogEntry) {
        confirmation.request(.init(id: entry.id, name: entry.name))
        WatchHaptics.tap()
    }

    /// Only mutation path; reached from the confirmation dialog's Add.
    private func performConfirmedAdd() {
        guard case .ready(let exercise) = shell.phase else { confirmation.cancel(); return }
        guard let result = confirmation.confirm(add: {
            model.addSuggestedExercise(id: $0, name: $1, sets: exercise.plannedSets,
                                       repRange: exercise.repRange)
        }) else { return }
        let outcome = WatchExerciseAddPresenter.outcome(for: result)
        switch outcome.feedback {
        case .success:
            WatchHaptics.success()
            onAdded()
        case .failure:
            WatchHaptics.failure()
            AccessibilityNotification.Announcement(outcome.message).post()
        }
    }

    private func messageView(_ text: String, retry: Bool, id: String) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(WatchType.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(id)
                if retry {
                    Button {
                        WatchHaptics.tap()
                        shell.retry(activeNames: activeNames, activeWorkingSets: activeSets)
                    } label: {
                        Text("Retry")
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watchSuggest.retry")
                }
                backButton
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
    }

    private var backButton: some View {
        Button {
            WatchHaptics.tap()
            onBack()
        } label: {
            Label("Back", systemImage: "chevron.left")
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        }
        .accessibilityIdentifier("watchSuggest.back")
    }

    private var activeNames: [String] {
        let session = model.session
        return (session?.plannedExerciseNames ?? []) + (session?.exercisesInOrder.map(\.name) ?? [])
    }

    private var activeSets: [WatchSuggestionSet] {
        (model.session?.orderedSets ?? []).compactMap { set in
            guard let name = set.exercise?.name else { return nil }
            return WatchSuggestionSet(exerciseName: name, isWarmup: set.isWarmup)
        }
    }
}
