import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

// MARK: - Strength set flow state (Rest → effort → log + Undo)

public enum StrengthSetPhase: Equatable, Sendable {
    case set
    case rest
}

/// One logged set while the Rest surface is up. Effort is optional and can be
/// attached while resting without ever blocking the next set.
public struct LoggedSetRestState: Equatable, Sendable {
    public let setID: UUID
    public let exerciseID: UUID
    public let exerciseName: String
    public let weightKg: Double
    public let reps: Int
    public var effortRPE: Double?
    public var effortMode: WatchEffortMode
    public let nextSetNumber: Int
    public let nextSetTotal: Int

    public init(setID: UUID, exerciseID: UUID, exerciseName: String,
                weightKg: Double, reps: Int, effortRPE: Double? = nil,
                effortMode: WatchEffortMode = .rir,
                nextSetNumber: Int, nextSetTotal: Int) {
        self.setID = setID
        self.exerciseID = exerciseID
        self.exerciseName = exerciseName
        self.weightKg = weightKg
        self.reps = reps
        self.effortRPE = effortRPE
        self.effortMode = effortMode
        self.nextSetNumber = nextSetNumber
        self.nextSetTotal = nextSetTotal
    }
}

/// Optional "Reps left?" chips. RIR 3+ maps to RPE 7, then 2→8, 1→9, 0→10;
/// RPE mode presents the same choices as 7/8/9/10.
public enum RestEffortChoice: String, CaseIterable, Equatable, Sendable, Identifiable {
    case threePlus
    case two
    case one
    case zero

    public var id: String { rawValue }

    public var rirValue: Int {
        switch self {
        case .threePlus: return 3
        case .two: return 2
        case .one: return 1
        case .zero: return 0
        }
    }

    public var rpeValue: Double {
        Double(10 - rirValue)
    }

    public func label(mode: WatchEffortMode) -> String {
        switch mode {
        case .rir:
            return self == .threePlus ? "3+" : String(rirValue)
        case .rpe:
            return String(Int(rpeValue))
        }
    }

    public static func choices(for mode: WatchEffortMode) -> [RestEffortChoice] {
        switch mode {
        case .rir, .rpe:
            return Self.allCases
        }
    }

    public static func choice(forRPE rpe: Double) -> RestEffortChoice? {
        let rounded = rpe.rounded()
        return Self.allCases.first { $0.rpeValue == rounded }
    }
}

/// Ordered state for the primary strength chain:
/// Log set → Rest (effort optional) → Start set N → … → Done.
public struct StrengthSetFlowState: Equatable, Sendable {
    public private(set) var phase: StrengthSetPhase = .set
    public private(set) var loggedSet: LoggedSetRestState?

    public init() {}

    @discardableResult
    public mutating func logSet(setID: UUID,
                                exerciseID: UUID,
                                exerciseName: String,
                                weightKg: Double,
                                reps: Int,
                                restRunning: Bool,
                                nextSetNumber: Int,
                                nextSetTotal: Int) -> StrengthSetPhase {
        loggedSet = LoggedSetRestState(
            setID: setID, exerciseID: exerciseID, exerciseName: exerciseName,
            weightKg: weightKg, reps: reps,
            nextSetNumber: nextSetNumber, nextSetTotal: nextSetTotal)
        phase = restRunning ? .rest : .set
        return phase
    }

    /// Attaches effort to the already-committed set; effort is never a
    /// blocking step before Log set.
    public mutating func selectEffort(_ choice: RestEffortChoice, mode: WatchEffortMode) {
        guard phase == .rest, var set = loggedSet else { return }
        set.effortMode = mode
        set.effortRPE = choice.rpeValue
        loggedSet = set
    }

    /// Skipping the optional effort question keeps the logged set untouched.
    public mutating func skipEffort() {}

    @discardableResult
    public mutating func advanceToNextSet() -> StrengthSetPhase {
        if phase == .rest { phase = .set }
        return phase
    }

    /// Removes the in-memory rest state for the just-logged set and returns its
    /// id so the caller can delete the matching persisted row (existing Undo).
    @discardableResult
    public mutating func undoLastLog() -> UUID? {
        guard let set = loggedSet else { return nil }
        loggedSet = nil
        phase = .set
        return set.setID
    }
}

// MARK: - First-time how-to per exercise

public struct ExerciseHowToSeenStore {
    private let defaults: DefaultsStoring
    private let key = "redesign.howToSeenExerciseIDs"

    public init(defaults: DefaultsStoring = UserDefaults.standard) {
        self.defaults = defaults
    }

    public func hasSeen(exerciseID: UUID?, name: String) -> Bool {
        let identity = identityKey(exerciseID: exerciseID, name: name)
        return (defaults.stringArray(forKey: key) ?? []).contains(identity)
    }

    public func shouldAutoOpen(exerciseID: UUID?, name: String) -> Bool {
        !hasSeen(exerciseID: exerciseID, name: name)
    }

    public func markSeen(exerciseID: UUID?, name: String) {
        let identity = identityKey(exerciseID: exerciseID, name: name)
        var seen = defaults.stringArray(forKey: key) ?? []
        guard !seen.contains(identity) else { return }
        seen.append(identity)
        defaults.set(seen, forKey: key)
    }

    private func identityKey(exerciseID: UUID?, name: String) -> String {
        if let exerciseID {
            return "id:\(exerciseID.uuidString.lowercased())"
        }
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .localizedLowercase
        return "name:\(normalized)"
    }
}

// MARK: - Best-fit suggestion cycling (Add exercise)

/// Presentation helper around the existing single-exercise suggestion engine.
/// It only remembers which candidates the user has already seen, so "Another"
/// cycles to the next eligible movement without changing the engine.
public struct BestFitSuggestionCycler: Equatable, Sendable {
    public private(set) var excludedCandidateIDs: Set<String>

    public init(excludedCandidateIDs: Set<String> = []) {
        self.excludedCandidateIDs = excludedCandidateIDs
    }

    public func suggestion(input: SuggestedWorkoutInput,
                           style: SuggestedWorkoutStyle,
                           alreadyAllocatedByMuscle: [String: Double] = [:],
                           priorityMuscle: MuscleGroup? = nil) -> SuggestedWorkoutExercise? {
        SuggestedWorkoutGenerator.suggestSingleExercise(
            input: input,
            style: style,
            alreadyAllocatedByMuscle: alreadyAllocatedByMuscle,
            excludingCandidateIDs: excludedCandidateIDs,
            allowPersonalizedFallback: style == .personalized,
            priorityMuscle: priorityMuscle)
    }

    /// Advances past the current suggestion and returns the next eligible one.
    public mutating func advance(input: SuggestedWorkoutInput,
                                 style: SuggestedWorkoutStyle,
                                 alreadyAllocatedByMuscle: [String: Double] = [:],
                                 priorityMuscle: MuscleGroup? = nil,
                                 after current: SuggestedWorkoutExercise?) -> SuggestedWorkoutExercise? {
        if let current { excludedCandidateIDs.insert(current.candidateID) }
        let next = suggestion(input: input, style: style,
                              alreadyAllocatedByMuscle: alreadyAllocatedByMuscle,
                              priorityMuscle: priorityMuscle)
        if let next { excludedCandidateIDs.insert(next.candidateID) }
        return next
    }

    /// Sequential additional suggestions (for the More ideas list).
    public func suggestions(input: SuggestedWorkoutInput,
                            style: SuggestedWorkoutStyle,
                            alreadyAllocatedByMuscle: [String: Double] = [:],
                            priorityMuscle: MuscleGroup? = nil,
                            count: Int) -> [SuggestedWorkoutExercise] {
        guard count > 0 else { return [] }
        var seen = excludedCandidateIDs
        var result: [SuggestedWorkoutExercise] = []
        for _ in 0..<count {
            guard let next = SuggestedWorkoutGenerator.suggestSingleExercise(
                input: input, style: style,
                alreadyAllocatedByMuscle: alreadyAllocatedByMuscle,
                excludingCandidateIDs: seen,
                allowPersonalizedFallback: style == .personalized,
                priorityMuscle: priorityMuscle) else { break }
            result.append(next)
            seen.insert(next.candidateID)
        }
        return result
    }
}

// MARK: - Plan checklist status

public struct StrengthPlanRow: Identifiable, Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case done
        case current(set: Int, total: Int)
        case planned(total: Int)
    }

    public let id: UUID
    public let name: String
    public let status: Status

    public init(id: UUID, name: String, status: Status) {
        self.id = id
        self.name = name
        self.status = status
    }
}

public enum StrengthPlanChecklistPresenter {
    public static func rows(contexts: [SessionRenderModel.ExerciseContext],
                            activeExerciseID: UUID?) -> [StrengthPlanRow] {
        contexts.map { ctx in
            let completed = ctx.sets.filter { !$0.isWarmup }.count
            let workingPending = ctx.pendingSets.filter { $0.kind != .warmup }
            // Partners train a planned exercise together: every completed row
            // (owner or partner) counts once, and every outstanding row is the
            // shared remaining total (five planned sets never read as ten).
            let pendingCount = workingPending.isEmpty ? ctx.pendingReps.count : workingPending.count
            let total = max(completed + pendingCount, workingPending.count)
            let status: StrengthPlanRow.Status
            if pendingCount == 0, completed > 0 {
                status = .done
            } else if ctx.exerciseID == activeExerciseID, !workingPending.isEmpty {
                status = .current(set: completed + 1, total: max(total, completed + 1))
            } else {
                status = .planned(total: max(total, 1))
            }
            return StrengthPlanRow(id: ctx.exerciseID,
                                   name: ctx.name.localizedExerciseName,
                                   status: status)
        }
    }
}

// MARK: - Rest primary action (SPEC §4.6 / §9.2)

public enum StrengthRestPrimaryAction: Equatable, Sendable {
    case startSet(number: Int)
    case finish
}

public struct StrengthNextPlannedSet: Equatable, Sendable {
    public let exerciseID: UUID
    public let exerciseName: String
    public let setNumber: Int
    public let targetReps: Int

    public init(exerciseID: UUID, exerciseName: String,
                setNumber: Int, targetReps: Int) {
        self.exerciseID = exerciseID
        self.exerciseName = exerciseName
        self.setNumber = setNumber
        self.targetReps = targetReps
    }
}

/// Applies the "a session ends after the last planned set" correction without
/// changing the render engine. Ghost suggestions (enter-as-you-go work) are
/// intentionally not part of this query; more work is only added explicitly.
public enum StrengthSetFlowRouter {
    public static func nextPlannedSet(contexts: [SessionRenderModel.ExerciseContext])
        -> StrengthNextPlannedSet? {
        for context in contexts where !context.pendingSets.isEmpty {
            if let pending = context.pendingSets.first {
                return StrengthNextPlannedSet(
                    exerciseID: context.exerciseID,
                    exerciseName: context.name,
                    setNumber: context.workingSetNumber(for: pending),
                    targetReps: pending.targetReps)
            }
        }
        for context in contexts where !context.pendingReps.isEmpty {
            if let reps = context.pendingReps.first {
                let index = context.sets.filter { !$0.isWarmup }.count
                return StrengthNextPlannedSet(
                    exerciseID: context.exerciseID,
                    exerciseName: context.name,
                    setNumber: index + 1,
                    targetReps: reps)
            }
        }
        return nil
    }

    public static func restPrimaryAction(contexts: [SessionRenderModel.ExerciseContext])
        -> StrengthRestPrimaryAction {
        guard let next = nextPlannedSet(contexts: contexts) else { return .finish }
        return .startSet(number: next.setNumber)
    }

    /// True when the working set being logged is the last outstanding planned
    /// set for this performer. That set still enters Rest (SPEC §4.6/§9.2), with
    /// Finish workout as the primary action.
    public static func isFinalPlannedWorkingSet(
        contexts: [SessionRenderModel.ExerciseContext],
        performerID: UUID?,
        kind: SetKind) -> Bool {
        guard kind != .warmup else { return false }
        let remaining = contexts.reduce(0) { total, context in
            if !context.pendingSets.isEmpty {
                return total + context.pendingSets.filter {
                    $0.kind != .warmup && $0.performerID == performerID
                }.count
            }
            guard performerID == nil else { return total }
            return total + context.pendingReps.count
        }
        return remaining == 1
    }
}

/// Set-card geometry contract (SPEC §4.6 / §9.4): the two-frame band stays at
/// least 110 pt tall on short phones; numerals shrink first.
public enum StrengthSetCardLayoutPolicy {
    public static let bandHeight: Double = 130
    public static let minimumBandHeight: Double = 110
    public static let restImageSize: Double = 64
    public static let regularMetricSize: Double = 76
    public static let compactMetricSize: Double = 54

    public static func metricSize(isCompactHeight: Bool) -> Double {
        isCompactHeight ? compactMetricSize : regularMetricSize
    }

    public static func resolvedBandHeight(isCompactHeight: Bool) -> Double {
        max(minimumBandHeight, isCompactHeight ? minimumBandHeight : bandHeight)
    }
}
