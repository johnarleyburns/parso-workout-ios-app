import CadenceCore
import Foundation

/// Pure proposed delta for swapping a movement mid-workout. It never writes:
/// zero saved sets replace in place; saved sets retain the original movement,
/// order and committed set UUIDs, and insert a pending replacement after it.
public struct SessionMovementReplacement: Equatable, Sendable {
    public struct Prescription: Equatable, Sendable {
        public let performerID: UUID?
        public let pendingSets: Int
        public let targetReps: ClosedRange<Int>?
        public let targetEffort: Int?

        public init(performerID: UUID?, pendingSets: Int,
                    targetReps: ClosedRange<Int>? = nil,
                    targetEffort: Int? = nil) {
            self.performerID = performerID
            self.pendingSets = max(0, pendingSets)
            self.targetReps = targetReps
            self.targetEffort = targetEffort
        }
    }

    public enum Placement: Equatable, Sendable {
        case replaceInPlace(slotID: UUID, movementID: UUID, name: String)
        case insertAfter(slotID: UUID, movementID: UUID, name: String,
                         retainedCommittedSetIDs: [UUID])
    }

    public let placement: Placement
    public let pendingPrescriptions: [Prescription]
    public let totalPlannedWork: Int

    public static func propose(slotID: UUID,
                               originalName: String,
                               originalCommittedSetIDs: [UUID],
                               replacementMovementID: UUID,
                               replacementName: String,
                               lifterPending: [Prescription]) -> SessionMovementReplacement {
        let total = lifterPending.reduce(0) { $0 + $1.pendingSets }
        if originalCommittedSetIDs.isEmpty {
            return SessionMovementReplacement(
                placement: .replaceInPlace(slotID: slotID,
                                           movementID: replacementMovementID,
                                           name: replacementName),
                pendingPrescriptions: lifterPending,
                totalPlannedWork: total)
        }
        return SessionMovementReplacement(
            placement: .insertAfter(slotID: slotID,
                                    movementID: replacementMovementID,
                                    name: replacementName,
                                    retainedCommittedSetIDs: originalCommittedSetIDs),
            pendingPrescriptions: lifterPending,
            totalPlannedWork: total)
    }

    /// Independent remaining sets per lifter: planned minus that lifter's
    /// committed working sets, floored at zero.
    public static func remainingSets(planned: [UUID?: Int],
                                     committed: [UUID?: Int]) -> [UUID?: Int] {
        var output: [UUID?: Int] = [:]
        for (lifter, count) in planned {
            output[lifter] = max(0, count - (committed[lifter] ?? 0))
        }
        return output
    }

    /// Recalculates per-lifter pending prescriptions after an edit or swap,
    /// preserving each lifter's original pending targets when provided.
    public static func pendingAfterSwap(lifters: [UUID?],
                                        planned: [UUID?: Int],
                                        committed: [UUID?: Int],
                                        originalPreferredTargets: [UUID?: ClosedRange<Int>] = [:],
                                        replacementTargets: [UUID?: ClosedRange<Int>] = [:])
        -> [Prescription] {
        let remaining = remainingSets(planned: planned, committed: committed)
        return lifters.map { lifter in
            Prescription(
                performerID: lifter,
                pendingSets: remaining[lifter] ?? 0,
                targetReps: originalPreferredTargets[lifter] ?? replacementTargets[lifter],
                targetEffort: nil)
        }.filter { $0.pendingSets > 0 || lifters.count == 1 }
    }
}
