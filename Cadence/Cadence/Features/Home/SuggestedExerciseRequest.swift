import Foundation
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Immutable input for the single-exercise chooser. SwiftData objects stop at
/// this boundary; the generator can therefore run away from the main actor.
struct SuggestedExerciseRequest: Identifiable, Sendable {
    let id = UUID()
    let input: SuggestedWorkoutInput
    let style: SuggestedWorkoutStyle
    let alreadyAllocatedByMuscle: [String: Double]
    let excludingCandidateIDs: Set<String>
    let priorityMuscle: MuscleGroup?

    init(input: SuggestedWorkoutInput,
         style: SuggestedWorkoutStyle,
         alreadyAllocatedByMuscle: [String: Double],
         excludingCandidateIDs: Set<String>,
         priorityMuscle: MuscleGroup? = nil) {
        self.input = input
        self.style = style
        self.alreadyAllocatedByMuscle = alreadyAllocatedByMuscle
        self.excludingCandidateIDs = excludingCandidateIDs
        self.priorityMuscle = priorityMuscle
    }
}

/// Builds the same catalog and history snapshot used by full suggested plans.
/// The core overload takes only Sendable values so live workout entry can run
/// it on a background ModelContext instead of blocking the main actor.
enum SuggestedExerciseRequestFactory {
    @MainActor
    static func make(context: ModelContext,
                     settings: AppSettings,
                     style: SuggestedWorkoutStyle,
                     existingExerciseNames: [String],
                     alreadyAllocatedByMuscle: [String: Double],
                     excludingSessionID: UUID? = nil,
                     priorityMuscle: MuscleGroup? = nil) throws -> SuggestedExerciseRequest {
        try make(context: context,
                 trainingGoal: settings.trainingGoal,
                 experienceLevel: settings.experienceLevel,
                 schedule: settings.coachSchedulePreferences,
                 preferredWorkoutStyle: settings.preferredWorkoutStyle,
                 allowedEquipmentIDs: settings.allowedEquipmentIDs,
                 style: style,
                 existingExerciseNames: existingExerciseNames,
                 alreadyAllocatedByMuscle: alreadyAllocatedByMuscle,
                 excludingSessionID: excludingSessionID,
                 priorityMuscle: priorityMuscle)
    }

    /// Off-main entry for live workout Add Exercise: captures settings values
    /// on the main actor, then reads sessions/exercises on a background context.
    @MainActor
    static func makeAsync(container: ModelContainer,
                          settings: AppSettings,
                          style: SuggestedWorkoutStyle,
                          existingExerciseNames: [String],
                          alreadyAllocatedByMuscle: [String: Double],
                          excludingSessionID: UUID? = nil,
                          priorityMuscle: MuscleGroup? = nil) async -> SuggestedExerciseRequest? {
        let trainingGoal = settings.trainingGoal
        let experienceLevel = settings.experienceLevel
        let schedule = settings.coachSchedulePreferences
        let preferred = settings.preferredWorkoutStyle
        let allowed = settings.allowedEquipmentIDs
        return await Task.detached(priority: .userInitiated) {
            let background = ModelContext(container)
            return try? make(context: background,
                             trainingGoal: trainingGoal,
                             experienceLevel: experienceLevel,
                             schedule: schedule,
                             preferredWorkoutStyle: preferred,
                             allowedEquipmentIDs: allowed,
                             style: style,
                             existingExerciseNames: existingExerciseNames,
                             alreadyAllocatedByMuscle: alreadyAllocatedByMuscle,
                             excludingSessionID: excludingSessionID,
                             priorityMuscle: priorityMuscle)
        }.value
    }

    static func make(context: ModelContext,
                     trainingGoal: TrainingGoal,
                     experienceLevel: ExperienceLevel,
                     schedule: CoachSchedulePreferences,
                     preferredWorkoutStyle: SuggestedWorkoutStyle,
                     allowedEquipmentIDs: Set<String>,
                     style: SuggestedWorkoutStyle,
                     existingExerciseNames: [String],
                     alreadyAllocatedByMuscle: [String: Double],
                     excludingSessionID: UUID? = nil,
                     priorityMuscle: MuscleGroup? = nil) throws -> SuggestedExerciseRequest {
        let allSessions = try WorkoutRepository.allSessions(context)
        let history = allSessions.filter {
            $0.id != excludingSessionID && $0.countsAsStrengthHistory
        }
        let historyWorkingSetCount = history.reduce(0) { $0 + $1.completedOwnerWorkingSetCount }
        let historyWorkoutCount = history.filter { $0.completedOwnerWorkingSetCount > 0 }.count
        let historyKeys = try ExerciseHistoryIndexStore.personalizedExerciseKeys(
            sessions: history,
            storageURL: ExerciseHistoryIndexStore.defaultStorageURL())
        let exercises = try WorkoutRepository.allExercises(context)
        let trackedIDs = Set(schedule.trackedMuscleGroups.map(\.rawValue))
        let persisted = exercises.map { exercise in
            SuggestedExerciseCandidate(
                id: ExerciseSuggestionExclusionKey.forExercise(exercise),
                name: exercise.name,
                mechanics: exercise.mechanicsValue ?? .compound,
                primaryMuscles: exercise.primaryMuscles,
                secondaryMuscles: exercise.secondaryMuscles,
                equipment: exercise.equipmentValue,
                requiredSetup: exercise.requiredSetup,
                volumeEligible: exercise.volumeEligible,
                trainingTypes: exercise.trainingTypes,
                modalities: exercise.modalities,
                sportContexts: exercise.sportContexts,
                isPersonalized: historyKeys.contains(ExerciseSuggestionExclusionKey.forExercise(exercise)))
        }
        let usable = persisted.contains { candidate in
            candidate.volumeEligible &&
            (candidate.primaryMuscles + candidate.secondaryMuscles).contains { muscle in
                guard let group = MuscleGroup.canonical(muscle) else { return false }
                return trackedIDs.isEmpty || trackedIDs.contains(group.rawValue)
            }
        }
        let exclusionKeys = try ExerciseSuggestionExclusionStore.activeKeys(in: context)
        let candidates: [SuggestedExerciseCandidate]
        if usable {
            candidates = SuggestedExerciseFilter.excluding(persisted, keys: exclusionKeys)
        } else {
            let starter = ExerciseLibrary.starter.map { template in
                let candidate = SuggestedExerciseCandidate(template: template)
                return SuggestedExerciseCandidate(
                    id: candidate.id, name: candidate.name, mechanics: candidate.mechanics,
                    primaryMuscles: candidate.primaryMuscles,
                    secondaryMuscles: candidate.secondaryMuscles,
                    equipment: candidate.equipment, requiredSetup: candidate.requiredSetup, volumeEligible: candidate.volumeEligible,
                    trainingTypes: candidate.trainingTypes, modalities: candidate.modalities,
                    sportContexts: candidate.sportContexts,
                    isPersonalized: historyKeys.contains(candidate.id))
            }
            let historical = persisted.filter(\.isPersonalized)
            candidates = SuggestedExerciseFilter.excluding(starter + historical,
                                                            keys: exclusionKeys)
        }
        let normalizedExisting = Set(existingExerciseNames.map { $0.localizedLowercase })
        let existingIDs = Set(candidates.filter {
            normalizedExisting.contains($0.name.localizedLowercase)
        }.map(\.id))
        let facts = TrainingFacts.make(sessions: history,
                                       goal: trainingGoal,
                                       experience: experienceLevel)
        let historyData = historyWorkingSetCount > 0
            ? TrainingEngineBridge.historyData(from: history, subjectId: "cladiron-local")
            : nil
        let input = SuggestedWorkoutInput(
            completedSetsByMuscle: facts.weeklySetsByMuscle,
            candidates: candidates,
            historyData: historyData,
            historyWorkoutCount: historyWorkoutCount,
            historyWorkingSetCount: historyWorkingSetCount,
            recentlyCompletedCandidateIDs: RecentSuggestionExclusion.candidateIDs(
                sessions: history, excludingSessionID: excludingSessionID, candidates: candidates),
            trackedGroups: schedule.trackedMuscleGroups,
            preferredSetsPerExercise: schedule.desiredSetsPerExercise,
            mostRecentExerciseWorkingSets: RecentSuggestionExclusion.mostRecentExerciseSetCount(
                sessions: history, excludingSessionID: excludingSessionID),
            trainingGoal: trainingGoal,
            preferredStyle: preferredWorkoutStyle,
            engineContext: SuggestedWorkoutEngineContext(
                experience: experienceLevel,
                schedule: schedule,
                availableEquipment: Equipment.allCases,
                environment: "commercial_gym",
                asOf: Date()),
            allowedEquipmentIDs: allowedEquipmentIDs)
        return SuggestedExerciseRequest(input: input,
                                        style: style,
                                        alreadyAllocatedByMuscle: alreadyAllocatedByMuscle,
                                        excludingCandidateIDs: existingIDs,
                                        priorityMuscle: priorityMuscle)
    }
}
