import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct RecoveryOptionsView: View {
    /// Preselected instantly; exclusions and the latest workout are resolved on
    /// a background ModelContext so opening Easy options never walks full
    /// SwiftData history on the main actor.
    @State private var resistancePlan = RecoveryOptionsPresenter.resistancePlan()

    let onResistance: (EditablePlan) -> Void
    let onCardio: (CoachSession) -> Void
    let onYoga: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Keep these optional sessions light. Review the setup before starting, and shorten or stop if you feel uncomfortable.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !resistancePlan.exercises.isEmpty {
                    Section("Light resistance") {
                        Button {
                            onResistance(resistancePlan)
                        } label: {
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text("Light resistance")
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Text("\(resistancePlan.exercises.map { $0.name.localizedExerciseName }.joined(separator: ", ")) · 1 × 8 · no added weight · at least 5 reps left in reserve")
                                    .cadenceFont(.body)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                        }
                    }
                }
                Section("Easy cardio") {
                    ForEach(RecoveryOptionsPresenter.cardio) { session in
                        Button { onCardio(session) } label: {
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text(session.title)
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Text(session.subtitle)
                                    .cadenceFont(.body)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                        }
                    }
                }
                Section("Easy yoga") {
                    Button(action: onYoga) {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(RecoveryOptionsPresenter.easyYogaTitle)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Text(RecoveryOptionsPresenter.easyYogaSubtitle)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                    }
                    .accessibilityIdentifier("home.recovery.yoga")
                }
                Section {
                    CoachSourcesLink(citationIds: RecoveryOptionsPresenter.citationIDs,
                                     contexts: [:], identifier: "home.recovery.science")
                }
            }
            .listStyle(.insetGrouped)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Easy options")
            .toolbar { ToolbarItem(placement: .cancellationAction) { CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() } } }
            .task { await refreshResistancePlan() }
        }
    }

    private func refreshResistancePlan() async {
        let container = context.container
        let candidates = RecoveryOptionsPresenter.resistancePlan().exercises.compactMap { exercise in
            ExerciseLibrary.template(matching: exercise.name).map { SuggestedExerciseCandidate(template: $0) }
        }
        let resolved = await Task.detached(priority: .userInitiated) {
            let background = ModelContext(container)
            let sessions = (try? WorkoutRepository.allSessions(background)) ?? []
            let lastWorkoutIDs = RecentSuggestionExclusion.candidateIDs(
                sessions: sessions, candidates: candidates)
            let exclusionKeys = (try? ExerciseSuggestionExclusionStore.activeKeys(in: background)) ?? []
            return RecoveryOptionsPresenter.resistancePlan(
                excludedKeys: exclusionKeys.union(lastWorkoutIDs))
        }.value
        guard !Task.isCancelled else { return }
        if resistancePlan != resolved {
            resistancePlan = resolved
        }
    }
}

extension HomeView {
    var recoveryOptionsSheet: some View {
        RecoveryOptionsView(
            onResistance: { plan in
                recoveryOptionsPresented = false
                Task { @MainActor in
                    await Task.yield()
                    workoutEditorPlan = plan
                }
            },
            onCardio: { session in
                recoveryOptionsPresented = false
                Task { @MainActor in
                    await Task.yield()
                    launchDecision(session)
                }
            },
            onYoga: {
                recoveryOptionsPresented = false
                Task { @MainActor in
                    await Task.yield()
                    yogaPreferredPlanID = RecoveryOptionsPresenter.easyYogaPlanID
                    yogaHomePresented = true
                }
            })
    }
}
