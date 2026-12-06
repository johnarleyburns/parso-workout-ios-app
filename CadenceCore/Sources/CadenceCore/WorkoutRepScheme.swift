import Foundation

/// The workout-wide set/rep scheme shared by the phone and Watch workout faces.
///
/// A session may already carry a per-exercise prescription (a preset plan, a
/// reused workout, partner plans). This helper only answers the questions the
/// live workout UI asks: which scheme is the workout currently using, what was
/// the last scheme in history, and how do we change the default without
/// rewriting an exercise that has already started.
public enum WorkoutRepScheme {
    /// The pre-filled scheme when the athlete has no history yet.
    public static let fallback: [Int] = [8, 8, 8]

    /// Olympic-style single-rep sets live in the same catalog as the ladders.
    public static let olympicSingles: [[Int]] = [
        Array(repeating: 1, count: 10),
        Array(repeating: 1, count: 20),
    ]

    public static func isValid(_ reps: [Int]) -> Bool {
        !reps.isEmpty && reps.count <= 30 && reps.allSatisfy { (1...100).contains($0) }
    }

    /// The scheme a finished/ongoing session actually used. Preference order:
    /// the explicit workout ladder, the first explicit prescription, then the
    /// owner's logged working-set reps in first-appearance order.
    public static func used(by session: WorkoutSession) -> [Int]? {
        if isValid(session.plannedRepLadder) { return session.plannedRepLadder }
        if let prescription = session.plannedPrescriptions.first(where: { prescription in
            prescription.sets.contains { !$0.isWarmup && $0.kind != .warmup }
        }) {
            let reps = prescription.sets
                .filter { !$0.isWarmup && $0.kind != .warmup }
                .map(\.targetReps)
            if isValid(reps) { return reps }
        }
        for exercise in session.exercisesInOrder {
            let reps = session.orderedSets
                .filter {
                    $0.exercise?.id == exercise.id && $0.isOwnerSet && !$0.isWarmup
                }
                .map(\.reps)
            if isValid(reps) { return reps }
        }
        return nil
    }

    /// Newest completed/ongoing workout's scheme, excluding the session being
    /// configured. History is newest-first by date.
    public static func lastUsed(in sessions: [WorkoutSession],
                                excluding sessionID: UUID? = nil) -> [Int]? {
        sessions
            .filter { $0.id != sessionID && $0.deletedAt == nil }
            .sorted { $0.date > $1.date }
            .lazy
            .compactMap { used(by: $0) }
            .first
    }

    /// What the phone/Watch picker should show even for a legacy or not-yet-seeded
    /// session.
    public static func effective(for session: WorkoutSession?) -> [Int] {
        guard let session else { return fallback }
        return used(by: session) ?? fallback
    }

    /// Seed a new/legacy live session from the last workout's scheme (or the
    /// explicit plan it was launched with) before the user touches the picker.
    public static func seedIfNeeded(_ session: WorkoutSession,
                                    from sessions: [WorkoutSession]) {
        guard session.plannedRepLadder.isEmpty else { return }
        // A launched plan's own prescription wins; an empty Quick Lift inherits
        // the last workout's default.
        session.plannedRepLadder = used(by: session)
            ?? lastUsed(in: sessions, excluding: session.id)
            ?? fallback
        session.updatedAt = Date()
    }

    /// Apply a new default scheme:
    /// - an exercise that has already started keeps the scheme it began with
    ///   (its remaining rows are pinned to an explicit prescription);
    /// - an exercise that has not started follows the new scheme, including a
    ///   preset plan whose explicit rows are rewritten while their loads survive.
    @discardableResult
    public static func apply(_ reps: [Int], to session: WorkoutSession) -> Bool {
        guard isValid(reps), session.plannedRepLadder != reps else { return false }

        let priorScheme = isValid(session.plannedRepLadder)
            ? session.plannedRepLadder
            : (used(by: session) ?? fallback)
        let startedNames = Set(session.orderedSets.compactMap {
            $0.exercise?.name.lowercased()
        })

        var plans = session.plannedPrescriptions
        var planIndex: [String: Int] = [:]
        for (index, plan) in plans.enumerated() {
            planIndex[plan.exerciseName.lowercased()] = index
        }

        var names = session.plannedExerciseNames
        for set in session.orderedSets {
            guard let name = set.exercise?.name,
                  !names.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame })
            else { continue }
            names.append(name)
        }

        for name in names {
            let key = name.lowercased()
            if startedNames.contains(key) {
                // Freeze the started exercise exactly where it is today.
                if planIndex[key] == nil {
                    plans.append(PlannedExercisePrescription(
                        exerciseName: name,
                        sets: priorScheme.map { PlannedSetPrescription(targetReps: $0) }))
                    planIndex[key] = plans.count - 1
                }
                continue
            }

            // An exercise with no logged sets follows the new default. Preserve
            // its warm-up rows, loads, RPE and rest; change only working reps.
            guard let index = planIndex[key] else { continue }
            var plan = plans[index]
            let warmups = plan.sets.filter { $0.isWarmup || $0.kind == .warmup }
            let working = plan.sets.filter { !$0.isWarmup && $0.kind != .warmup }
            let rewritten = reps.enumerated().map { offset, target -> PlannedSetPrescription in
                if working.indices.contains(offset) {
                    var set = working[offset]
                    set.targetReps = target
                    set.isWarmup = false
                    set.kind = .working
                    return set
                }
                let last = working.last
                return PlannedSetPrescription(
                    targetReps: target,
                    targetWeightKg: last?.targetWeightKg,
                    targetLoadMode: last?.targetLoadMode,
                    oneRepMaxPercent: last?.oneRepMaxPercent,
                    targetRPE: last?.targetRPE,
                    restSeconds: last?.restSeconds)
            }
            plan.sets = warmups + rewritten
            plans[index] = plan
        }

        if !plans.isEmpty {
            session.setPlannedPrescriptionsPreservingExerciseNames(plans)
        }
        session.plannedRepLadder = reps
        // A deliberate scheme change re-targets reps; a one-off edited-rep
        // preference from an earlier set must not silently override it.
        session.setEntryRepOverridesJSON = ""
        session.updatedAt = Date()
        return true
    }
}
