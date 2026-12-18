import CadenceFeatures
import Foundation
import CadenceCore

/// Pure delete/swap edits for the Watch Strength preview. The view keeps its
/// draft arrays and calls these helpers so long-press actions are testable
/// without rendering SwiftUI and never mutate the source launch.
public enum WatchStrengthPreviewExerciseEdits {
    public struct Result: Equatable, Sendable {
        public var exerciseNames: [String]
        public var addedPrescriptions: [String: PlannedExercisePrescription]
        public var didChange: Bool

        public init(exerciseNames: [String],
                    addedPrescriptions: [String: PlannedExercisePrescription],
                    didChange: Bool) {
            self.exerciseNames = exerciseNames
            self.addedPrescriptions = addedPrescriptions
            self.didChange = didChange
        }
    }

    public static func removing(_ name: String,
                                from names: [String],
                                addedPrescriptions: [String: PlannedExercisePrescription]) -> Result {
        let remaining = names.filter { $0.caseInsensitiveCompare(name) != .orderedSame }
        let added = addedPrescriptions.filter { $0.key.caseInsensitiveCompare(name) != .orderedSame }
        return Result(exerciseNames: remaining, addedPrescriptions: added,
                      didChange: remaining.count != names.count)
    }

    /// Replaces `source` in place with `replacement`, preserving the source's
    /// sets/reps/RPE while clearing exercise-specific load and identity fields.
    public static func swapping(_ source: String, with replacement: String,
                                launch: WatchLiftLaunch,
                                names: [String],
                                addedPrescriptions: [String: PlannedExercisePrescription]) -> Result {
        let trimmed = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = names.firstIndex(where: { $0.caseInsensitiveCompare(source) == .orderedSame })
        else {
            return Result(exerciseNames: names, addedPrescriptions: addedPrescriptions, didChange: false)
        }
        guard trimmed.caseInsensitiveCompare(source) != .orderedSame else {
            return Result(exerciseNames: names, addedPrescriptions: addedPrescriptions, didChange: false)
        }
        guard !names.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return Result(exerciseNames: names, addedPrescriptions: addedPrescriptions, didChange: false)
        }

        let effective = WatchStrengthPreviewSetup(launch: launch).preparedLaunch(from: launch)
        let existing = addedPrescriptions.first {
            $0.key.caseInsensitiveCompare(source) == .orderedSame
        }?.value
        let payloadPrescription = effective.planPayload?.strength?.prescriptions.first {
            $0.exerciseName.caseInsensitiveCompare(source) == .orderedSame
        }
        let fallbackReps = effective.repLadder.isEmpty ? [8] : effective.repLadder
        let base = existing ?? payloadPrescription ?? PlannedExercisePrescription(
            exerciseName: source,
            sets: fallbackReps.map { PlannedSetPrescription(targetReps: $0) })
        var swapped = base
        swapped.sourceItemID = nil
        swapped.exerciseKey = nil
        swapped.exerciseName = trimmed
        swapped.sets = swapped.sets.map { original in
            var set = original
            set.sourceSetID = nil
            set.targetWeightKg = nil
            set.oneRepMaxPercent = nil
            set.targetLoadMode = nil
            return set
        }

        var nextNames = names
        nextNames[index] = trimmed
        var nextAdded = addedPrescriptions.filter {
            $0.key.caseInsensitiveCompare(source) != .orderedSame
                && $0.key.caseInsensitiveCompare(trimmed) != .orderedSame
        }
        nextAdded[trimmed] = swapped
        return Result(exerciseNames: nextNames, addedPrescriptions: nextAdded, didChange: true)
    }
}
