import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Muscle-coverage suggestion (Home "muscle groups" tile): offers a fresh session
/// built from catalog suggestions that fill this week's gaps and hands it back as a
/// transient `EditablePlan`.
struct MuscleGroupQuickStartView: View {
    let tiers: HomeDashboardPresenter.GapTiers
    private var missing: [MuscleGroup] { tiers.all }
    /// Hands a ready-to-start session back to Home to launch (live) + dismiss.
    let onStart: (WorkoutSession) -> Void
    /// Hands a transient editor plan back to Home so "Start with these" opens
    /// the Workout Plan editor instead of launching the session immediately.
    let onPlan: (EditablePlan) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings

    /// Already exclusion-filtered; computed off the main actor in `.task`.
    @State private var allowedSuggestions: [ExerciseTemplate] = []

    var body: some View {
        NavigationStack {
            List {
                if allowedSuggestions.isEmpty {
                    Section {
                        Text("You've hit every muscle group this week 💪")
                            .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityIdentifier("groupQuick.missing")
                    }
                }

                if !allowedSuggestions.isEmpty {
                    Section("Build from suggestions") {
                        ForEach(allowedSuggestions, id: \.id) { t in
                            HStack(spacing: CadenceTheme.rowGap) {
                                Text(t.name.localizedExerciseName)
                                    .cadenceFont(.body)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Spacer(minLength: 0)
                                Text(ExerciseLibrary.muscleGroups(of: t)
                                        .filter { missing.contains($0) }
                                        .map(\.displayName).joined(separator: ", "))
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .multilineTextAlignment(.trailing)
                            }
                            .frame(minHeight: CadenceTheme.rowMinHeight)
                        }
                        CoachSourcesLink(
                            citationIds: CitationRegistry.strengthVolumePool.citationIds,
                            identifier: "groupQuick.science")
                        Button {
                            buildFromSuggestions()
                        } label: {
                            Label("Start with these", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadencePrimaryButtonStyle())
                        .accessibilityIdentifier("groupQuick.buildStart")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Strength Workout")
            .navigationBarTitleDisplayMode(.inline)
            .task { await refresh() }
        }
    }

    /// Reads recent exclusions/history and runs the catalog cover on a
    /// background ModelContext so opening the sheet never blocks the UI.
    private func refresh() async {
        let missing = self.missing
        let container = context.container
        let picks = await Task.detached(priority: .userInitiated) {
            let background = ModelContext(container)
            let sessions = (try? WorkoutRepository.allSessions(background)) ?? []
            let lastWorkoutIDs = RecentSuggestionExclusion.candidateIDs(
                sessions: sessions,
                candidates: ExerciseLibrary.starter.map { SuggestedExerciseCandidate(template: $0) })
            let exclusionKeys = (try? ExerciseSuggestionExclusionStore.activeKeys(in: background)) ?? []
            let keys = exclusionKeys.union(lastWorkoutIDs)
            return ExerciseLibrary.suggestions(forMissing: missing, limit: max(6, missing.count)) {
                SuggestedExerciseFilter.allows($0, keys: keys)
            }
        }.value
        guard !Task.isCancelled else { return }
        allowedSuggestions = picks
    }

    private func buildFromSuggestions() {
        guard !allowedSuggestions.isEmpty else { return }
        var plan = EditablePlan.empty(warmup: settings.warmupMinutes, cooldown: settings.cooldownMinutes)
        plan.title = String(localized: "Workout")
        plan.exercises = allowedSuggestions.map { template in
            EditableExercise(
                name: template.name,
                sets: Array(repeating: EditableSet(targetReps: 10, targetWeight: nil), count: 3),
                notes: "")
        }
        Haptics.selection()
        dismiss()
        Task { @MainActor in
            await Task.yield()
            onPlan(plan)
        }
    }
}
