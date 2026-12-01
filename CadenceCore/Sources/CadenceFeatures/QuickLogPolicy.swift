import Foundation

/// Pure rules behind the one-tap set flow (iPhone) and partner rest (iPhone + Watch).
/// Foundation-only: builds and tests on Linux, shared by both app targets.
public enum QuickLogPolicy {

    public struct Inputs: Equatable, Sendable {
        /// Ordered target loads for THIS performer's rows of the same kind as the row
        /// being logged (warm-up rows pass the warm-up list, working rows the working list).
        public var plannedTargetsKg: [Double?]
        /// How many rows of that kind this performer has already logged.
        public var completedOfKind: Int
        public var targetReps: Int
        public var repsOverride: Int?
        /// This performer's last WORKING set of the exercise in this session.
        public var lastWorkingWeightKg: Double?
        /// History / rounded default the editor would open with.
        public var resolvedDefaultKg: Double?
        public var isWarmup: Bool
        public var isNonWeighted: Bool
        public var isBodyweight: Bool

        public init(plannedTargetsKg: [Double?], completedOfKind: Int, targetReps: Int,
                    repsOverride: Int? = nil, lastWorkingWeightKg: Double? = nil,
                    resolvedDefaultKg: Double? = nil, isWarmup: Bool = false,
                    isNonWeighted: Bool = false, isBodyweight: Bool = false) {
            self.plannedTargetsKg = plannedTargetsKg
            self.completedOfKind = completedOfKind
            self.targetReps = targetReps
            self.repsOverride = repsOverride
            self.lastWorkingWeightKg = lastWorkingWeightKg
            self.resolvedDefaultKg = resolvedDefaultKg
            self.isWarmup = isWarmup
            self.isNonWeighted = isNonWeighted
            self.isBodyweight = isBodyweight
        }
    }

    public enum Action: Equatable, Sendable {
        /// The check button logs the prefilled set immediately.
        case logNow(weightKg: Double, reps: Int)
        /// A required number is unknown (e.g. a partner's first set). Open the editor
        /// instead of silently logging 0 kg.
        case editFirst
    }

    public static func action(for i: Inputs) -> Action {
        let reps = i.isWarmup ? i.targetReps : (i.repsOverride ?? i.targetReps)
        guard reps > 0 else { return .editFirst }
        if i.isNonWeighted { return .logNow(weightKg: 0, reps: reps) }
        if let kg = weight(for: i), kg > 0 { return .logNow(weightKg: kg, reps: reps) }
        return i.isBodyweight ? .logNow(weightKg: 0, reps: reps) : .editFirst
    }

    /// The load the editor should open with, using the same precedence as the
    /// one-tap check (explicit ramp target → carried flat change → warm-up target
    /// → last working set → history).
    public static func preferredWeight(for i: Inputs) -> Double? {
        weight(for: i)
    }

    /// Precedence: a ramp/pyramid row's own target wins; on a FLAT prescription a
    /// deliberate change on the previous set carries forward; a warm-up never inherits a
    /// working load; ad-hoc rows fall back to last set, then history.
    static func weight(for i: Inputs) -> Double? {
        let target = i.plannedTargetsKg.indices.contains(i.completedOfKind)
            ? i.plannedTargetsKg[i.completedOfKind] : nil
        if i.isWarmup { return target }
        if let target, target > 0 {
            let targets = i.plannedTargetsKg.compactMap { $0 }.filter { $0 > 0 }
            let isFlat = targets.allSatisfy { $0 == targets.first }
            if isFlat, let last = i.lastWorkingWeightKg, last > 0 { return last }
            return target
        }
        return i.lastWorkingWeightKg ?? i.resolvedDefaultKg
    }

    // MARK: Unplanned flow — the suggested next ("ghost") set

    public struct SetValues: Equatable, Sendable {
        public var weightKg: Double
        public var reps: Int
        public init(weightKg: Double, reps: Int) {
            self.weightKg = weightKg
            self.reps = reps
        }
    }

    public struct Ghost: Equatable, Sendable {
        public enum Source: Equatable, Sendable { case thisSession, lastWorkout }
        public var values: SetValues
        public var source: Source
    }

    /// The row an enter-as-you-go exercise always shows next, so every set is one tap.
    public static func ghost(lastThisSession: SetValues?, lastWorkout: SetValues?) -> Ghost? {
        if let v = lastThisSession { return Ghost(values: v, source: .thisSession) }
        if let v = lastWorkout { return Ghost(values: v, source: .lastWorkout) }
        return nil
    }
}

/// Rest after a logged set when several lifters rotate. A hand-off to the next lifter is
/// not rest for anyone; the full rest starts when the round wraps.
public enum PartnerRestPolicy {
    /// - loggedIndex / nextIndex: roster positions (0-based, rotation order).
    /// - nextIndex nil: nobody owes another set here; caller applies transition rest.
    public static func restSeconds(base: Int, loggedIndex: Int, nextIndex: Int?,
                                   sameExercise: Bool, handoffSeconds: Int = 0) -> Int {
        guard let nextIndex, sameExercise, nextIndex != loggedIndex else { return base }
        return nextIndex > loggedIndex ? handoffSeconds : base
    }
}

/// Stable partner colours. Never derive a colour from `hashValue`: Swift reseeds it on
/// every launch, so a partner's colour would change each time the app opens.
public enum PerformerPalette {
    public static let slotCount = 6
    /// Slot among the session's partners, ordered by a stable key so reordering the
    /// rotation does not recolour anyone.
    public static func slot(for partnerID: UUID, among partnerIDs: [UUID]) -> Int {
        let ordered = partnerIDs.map(\.uuidString).sorted()
        return (ordered.firstIndex(of: partnerID.uuidString) ?? 0) % slotCount
    }
}
