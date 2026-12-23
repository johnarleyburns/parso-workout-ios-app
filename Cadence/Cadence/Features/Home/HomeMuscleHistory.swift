import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct HomeMuscleHistorySet: Identifiable, Equatable, Sendable {
    let id: UUID
    let reps: Int
    let effectiveLoadKg: Double
    let addedLoadKg: Double
    let usesBodyweight: Bool
    let completedAt: Date
}

struct HomeMuscleHistoryExercise: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let isDirect: Bool
    let sets: [HomeMuscleHistorySet]
}

struct HomeMuscleHistory: Identifiable, Equatable, Sendable {
    let group: MuscleGroup
    let displayName: String
    let creditedSets: Double
    let exercises: [HomeMuscleHistoryExercise]

    var id: MuscleGroup { group }
}

enum HomeMuscleHistoryPresenter {
    private struct ExerciseKey: Hashable {
        let group: MuscleGroup
        let exerciseID: UUID
        let exerciseName: String
        let isDirect: Bool
    }

    static func make(sessions: [WorkoutSession], since: Date, now: Date,
                     performerKey: String = VolumeSummaryPerformer.ownerKey) -> [HomeMuscleHistory] {
        var buckets: [ExerciseKey: [HomeMuscleHistorySet]] = [:]

        for session in sessions where session.deletedAt == nil && session.date >= since && session.date <= now {
            for set in session.orderedSets where !set.isWarmup && set.reps > 0 {
                let key = set.isOwnerSet
                    ? VolumeSummaryPerformer.ownerKey
                    : set.performedBy?.id.uuidString ?? "unknown-partner"
                guard key == performerKey else { continue }
                guard let exercise = set.exercise, exercise.volumeEligible else { continue }
                let direct = directGroups(for: exercise)
                let indirect = indirectGroups(for: exercise, excluding: direct)
                let detail = HomeMuscleHistorySet(
                    id: set.id,
                    reps: set.reps,
                    effectiveLoadKg: set.effectiveLoadKg,
                    addedLoadKg: set.weight,
                    usesBodyweight: set.usesBodyweight,
                    completedAt: set.completedAt)

                for group in direct {
                    let key = ExerciseKey(group: group, exerciseID: exercise.id,
                                          exerciseName: exercise.name, isDirect: true)
                    buckets[key, default: []].append(detail)
                }
                for group in indirect {
                    let key = ExerciseKey(group: group, exerciseID: exercise.id,
                                          exerciseName: exercise.name, isDirect: false)
                    buckets[key, default: []].append(detail)
                }
            }
        }

        return MuscleGroup.allCases.map { group in
            let entries = buckets
                .filter { $0.key.group == group }
                .map { key, sets in
                    HomeMuscleHistoryExercise(
                        id: "\(key.exerciseID.uuidString)-\(key.isDirect ? "direct" : "indirect")",
                        name: key.exerciseName,
                        isDirect: key.isDirect,
                        sets: sets.sorted {
                            if $0.completedAt != $1.completedAt {
                                return $0.completedAt < $1.completedAt
                            }
                            return $0.id.uuidString < $1.id.uuidString
                        })
                }
                .sorted {
                    if $0.isDirect != $1.isDirect { return $0.isDirect && !$1.isDirect }
                    return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                }
            let credited = entries.reduce(0.0) { total, entry in
                total + Double(entry.sets.count) * (entry.isDirect ? 1.0 : 0.5)
            }
            return HomeMuscleHistory(group: group, displayName: group.displayName,
                                     creditedSets: credited, exercises: entries)
        }
    }

    private static func directGroups(for exercise: Exercise) -> Set<MuscleGroup> {
        let direct = exercise.directMuscles
        return Set(direct.isEmpty ? MuscleGroup.canonicalize(exercise.primaryMuscles) : direct)
    }

    private static func indirectGroups(for exercise: Exercise,
                                       excluding direct: Set<MuscleGroup>) -> Set<MuscleGroup> {
        let indirect = exercise.indirectMuscles
        let fallback = MuscleGroup.canonicalize(exercise.secondaryMuscles)
        return Set(indirect.isEmpty ? fallback : indirect).subtracting(direct)
    }
}

struct HomeMuscleDetailSheet: View {
    let history: HomeMuscleHistory
    let unit: MeasurementUnitPreference
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var suggestionRequest: SuggestedExerciseRequest?
    @State private var suggestExerciseFailed = false

    private var weeklyTarget: Int {
        max(1, settings.coachSchedulePreferences.weeklySetsPerMuscleGoal)
    }

    var body: some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            HStack(alignment: .top, spacing: CadenceTheme.rowGap) {
                                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                    Text(history.displayName)
                                        .cadenceFont(.title)
                                        .foregroundStyle(CadenceTheme.textPrimary)
                                        .accessibilityAddTraits(.isHeader)
                                    Text("\(WeeklySetProgress.formattedSets(history.creditedSets)) credited sets this week")
                                        .cadenceFont(.body)
                                        .foregroundStyle(CadenceTheme.textSecondary)
                                }
                                Spacer(minLength: 0)
                                Text(WeeklySetProgress.zone(for: history.creditedSets).displayText)
                                    .cadenceFont(.captionSemibold)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .multilineTextAlignment(.trailing)
                            }
                            ProgressView(value: min(1, history.creditedSets / Double(weeklyTarget)))
                                .tint(CadenceTheme.accent)
                                .accessibilityLabel("Weekly muscle detail")
                                .accessibilityValue("\(WeeklySetProgress.formattedSets(history.creditedSets)) / \(weeklyTarget)")
                            HStack(spacing: CadenceTheme.rowGap) {
                                Text("Goal")
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                Text(verbatim: "\(weeklyTarget)")
                                    .cadenceFont(.captionSemibold)
                                    .monospacedDigit()
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Spacer(minLength: 0)
                            }
                            Text("Direct sets count once toward weekly volume, indirect sets count half, and stabilisers count zero.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cadenceCard()

                        HStack(alignment: .center, spacing: CadenceTheme.rowGap) {
                            Text("This week's exercises")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            Spacer(minLength: 0)
                            Button {
                                let container = modelContext.container
                                let appSettings = settings
                                let existingNames = history.exercises.map(\.name)
                                let priority = history.group
                                Task { @MainActor in
                                    let request = await SuggestedExerciseRequestFactory.makeAsync(
                                        container: container,
                                        settings: appSettings,
                                        style: .fitness,
                                        existingExerciseNames: existingNames,
                                        alreadyAllocatedByMuscle: [:],
                                        priorityMuscle: priority)
                                    guard !Task.isCancelled else { return }
                                    if let request {
                                        suggestionRequest = request
                                    } else {
                                        suggestExerciseFailed = true
                                    }
                                }
                            } label: {
                                Label("Suggest exercise", systemImage: "wand.and.stars")
                                    .cadenceFont(.captionSemibold)
                                    .frame(minHeight: CadenceTheme.hitTarget)
                            }
                            .buttonStyle(.bordered)
                            .tint(CadenceTheme.link)
                            .accessibilityIdentifier("home.week.muscleDetail.suggestExercise")
                        }

                        if history.exercises.isEmpty {
                            ContentUnavailableView("No logged work yet", systemImage: "figure.strengthtraining.traditional",
                                                   description: Text("Working sets for this muscle will appear here during the current week."))
                        } else {
                            VStack(spacing: CadenceTheme.cardSpacing) {
                                ForEach(history.exercises) { exercise in
                                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                                        HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                                            Text(exercise.name.localizedExerciseName)
                                                .cadenceFont(.bodySemibold)
                                                .foregroundStyle(CadenceTheme.textPrimary)
                                            Spacer(minLength: 0)
                                            Text(exercise.isDirect ? "Direct" : "Indirect")
                                                .cadenceFont(.captionSemibold)
                                                .foregroundStyle(exercise.isDirect ? CadenceTheme.success : CadenceTheme.textSecondary)
                                        }
                                        Text("\(exercise.sets.count) sets · \(repsLabel(exercise.sets)) · \(loadLabel(exercise.sets))")
                                            .cadenceFont(.caption)
                                            .foregroundStyle(CadenceTheme.textSecondary)
                                        Text(exercise.sets.map { set in
                                            "\(set.reps) reps @ \(loadLabel(set))"
                                        }.joined(separator: "  ·  "))
                                        .cadenceFont(.captionMonospaced)
                                        .foregroundStyle(CadenceTheme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .cadenceCard()
                                }
                            }
                        }
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                }
            }
            .navigationTitle("Weekly muscle detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .sheet(item: $suggestionRequest) { request in
            SuggestExerciseView(
                request: request,
                exerciseForName: { name in
                    ExerciseCatalogSnapshot.exercise(named: name, in: modelContext)
                },
                onAdd: nil)
        }
        .alert("Couldn't suggest an exercise", isPresented: $suggestExerciseFailed) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Exercise data could not be read. Try again after the catalog finishes loading.")
        }
    }

    private func repsLabel(_ sets: [HomeMuscleHistorySet]) -> String {
        sets.map { String($0.reps) }.joined(separator: "/") + " reps"
    }

    private func loadLabel(_ sets: [HomeMuscleHistorySet]) -> String {
        sets.map(loadLabel).joined(separator: "/")
    }

    private func loadLabel(_ set: HomeMuscleHistorySet) -> String {
        if set.usesBodyweight {
            return set.addedLoadKg > 0
                ? "BW + \(Format.weightValue(set.addedLoadKg, unit: unit, decimals: 1))"
                : "BW"
        }
        return Format.weightValue(set.effectiveLoadKg, unit: unit, decimals: 1)
    }
}
