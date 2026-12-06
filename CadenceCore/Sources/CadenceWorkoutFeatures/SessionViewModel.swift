import CadenceFeatures
import Foundation
import CadenceCore

/// Pure, session-derived computations lifted out of `SessionView` (test-pyramid
/// Phase 3): rep-ladder resolution, prescription lines, planned-only names,
/// last-weight defaulting, and load canonicalization. The view keeps `@Query` /
/// `@State` and the SwiftUI set table; it calls these for every derived value so
/// the rules are unit-tested headlessly instead of through XCUITest.
public enum SessionViewModel {

    /// Whether the set editor should default to a bodyweight set for an exercise.
    public static func isBodyweight(_ exercise: Exercise) -> Bool {
        exercise.equipmentValue == .bodyweight
            || ExerciseLoading.isBodyweight(named: exercise.name)
    }

    /// Movements whose load is not a meaningful input. These are separate from
    /// bodyweight movements, where an added load may still be logged.
    public static func isNonWeighted(_ exercise: Exercise) -> Bool {
        let name = exercise.name.lowercased()
        return name.contains("mountain climber") || name.contains("battling rope") || name.contains("glute ham raise")
            || name.contains("glute-ham raise") || exercise.volumeEligible == false
    }

    /// The one shared normalization for every set written by the strength screen.
    public static func normalizedSetEntry(
        exercise: Exercise,
        requestedWeightKg: Double,
        requestedUsesBodyweight: Bool
    ) -> (weightKg: Double, usesBodyweight: Bool) {
        if isNonWeighted(exercise) {
            // These movements have no external load field. Never carry a last,
            // planned, voice, or session-prescribed strength load into history.
            return (0, exercise.name.localizedCaseInsensitiveContains("mountain climber"))
        }
        return (
            max(0, requestedWeightKg),
            requestedUsesBodyweight || isBodyweight(exercise)
        )
    }

    /// Whether a set belongs to the given performer (nil ⇒ the owner / "Me").
    public static func setPerformedBy(_ set: SetEntry, performerID: UUID?) -> Bool {
        guard let performerID else { return set.isOwnerSet }
        return set.performedBy?.id == performerID
    }

    /// The effective rep-ladder for this session: the chosen scheme, or nil.
    public static func effectiveLadder(session: WorkoutSession) -> [Int]? {
        session.plannedRepLadder.isEmpty ? nil : session.plannedRepLadder
    }

    /// The owner's plan and ladder that seed a movement's defaults. Every
    /// movement follows the live workout's Rep Scheme unless it has its own
    /// explicit prescription; adding a movement is no longer an exception
    /// (field test 2026-12-05).
    public static func ownerPlanContext(
        session: WorkoutSession,
        exerciseName: String
    ) -> (ownerPlan: [PlannedSetPrescription], ownerLadder: [Int]?) {
        let ladder = effectiveLadder(session: session)
        if let ownerPlan = session.explicitPlannedSets(forPerformerID: nil,
                                                       exerciseName: exerciseName) {
            return (ownerPlan, ladder)
        }
        return ([], ladder)
    }

    /// How many planned set rows an exercise should pre-seed (ladder length).
    public static func plannedSetCount(session: WorkoutSession) -> Int {
        effectiveLadder(session: session)?.count ?? 0
    }

    /// Planned exercise names from a reused workout that have no sets yet.
    public static func plannedOnlyNames(session: WorkoutSession) -> [String] {
        let logged = Set(session.exercisesInOrder.map(\.name))
        return session.plannedExerciseNames.filter { !logged.contains($0) }
    }

    /// Nothing logged or planned yet → offer "Use Previous Workout".
    public static func isEmptySession(session: WorkoutSession) -> Bool {
        session.exercisesInOrder.isEmpty && plannedOnlyNames(session: session).isEmpty
    }

    /// Whether `name` is a movement the coach prescribed for this session (P5.3) —
    /// the one the prescribed load pre-fills the keypad for.
    public static func isPrescribedMovement(_ name: String, session: WorkoutSession) -> Bool {
        session.prescribedLoadKg > 0 && session.plannedExerciseNames.contains(name)
    }

    /// The most recent WORKING weight logged for `exercise` by `performerID` in THIS
    /// session. Warm-up rows must never prefill a working set (strength-flow v2 F6).
    public static func lastSessionWeight(session: WorkoutSession, exercise: Exercise,
                                         performerID: UUID?) -> Double? {
        lastSessionWeight(sets: session.orderedSets, exercise: exercise, performerID: performerID)
    }

    /// Same lookup against an already-sorted set snapshot, so callers that
    /// resolved `session.orderedSets` once do not sort it again per field.
    public static func lastSessionWeight(sets: [SetEntry], exercise: Exercise,
                                         performerID: UUID?) -> Double? {
        sets.reversed().first {
            !$0.isWarmup
                && $0.exercise?.id == exercise.id
                && setPerformedBy($0, performerID: performerID)
        }?.weight
    }

    /// The most recent prior-session display line for each planned-only
    /// movement, using the already-fetched recent-session window instead of a
    /// synchronous repository fetch in the view body.
    public static func plannedLastTimeTexts(
        names: [String],
        recentSessions: [WorkoutSession],
        excluding session: WorkoutSession,
        unit: MeasurementUnitPreference
    ) -> [String: String] {
        plannedLastTimeTexts(names: names, recentSessions: recentSessions,
                             excludingID: session.id, unit: unit)
    }

    /// Background-safe variant: only the session id is needed from the current
    /// workout, so the history walk can run off the main actor.
    public static func plannedLastTimeTexts(
        names: [String],
        recentSessions: [WorkoutSession],
        excludingID sessionID: UUID,
        unit: MeasurementUnitPreference
    ) -> [String: String] {
        guard !names.isEmpty else { return [:] }
        var result: [String: String] = [:]
        for name in names {
            let key = ExerciseLibrary.dedupKey(name)
            guard let past = recentSessions.first(where: { candidate in
                candidate.id != sessionID && candidate.exercisesInOrder.contains {
                    ExerciseLibrary.dedupKey($0.name) == key
                }
            }) else { continue }
            let sets = past.orderedSets.filter {
                !$0.isWarmup && $0.isOwnerSet
                    && ExerciseLibrary.dedupKey($0.exercise?.name ?? "") == key
            }
            guard !sets.isEmpty else { continue }
            result[name] = sets.map { Format.setLine($0, unit: unit) }
                .joined(separator: "  ·  ")
        }
        return result
    }

    /// Exercise names from recent workouts, sorted alphabetically and capped.
    /// Powers the unplanned-workout "Recent" chips under the exercise list.
    /// Callers pass a bounded window (the phone uses the past 14 days) so the
    /// chips reflect what the user actually trains lately instead of a fixed
    /// number of sessions.
    public static func recentExerciseNames(recentSessions: [WorkoutSession],
                                           excluding session: WorkoutSession,
                                           excludingNames: Set<String> = [],
                                           limit: Int = 3) -> [String] {
        var blocked = excludingNames
        for name in session.exercisesInOrder.map(\.name) + session.plannedExerciseNames {
            blocked.insert(name)
        }
        return recentExerciseNames(recentSessions: recentSessions,
                                   excludingID: session.id,
                                   excludingNames: blocked,
                                   limit: limit)
    }

    /// Background-safe variant that avoids passing the live session object
    /// across actors.
    public static func recentExerciseNames(recentSessions: [WorkoutSession],
                                           excludingID sessionID: UUID,
                                           excludingNames: Set<String> = [],
                                           limit: Int = 3) -> [String] {
        guard limit > 0 else { return [] }
        let blocked = Set(excludingNames.map { $0.lowercased() })
        var seen = blocked
        var result: [String] = []
        for past in recentSessions where past.id != sessionID && past.deletedAt == nil {
            for exercise in past.exercisesInOrder {
                let key = exercise.name.lowercased()
                guard seen.insert(key).inserted else { continue }
                result.append(exercise.name)
            }
        }
        return result
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            .prefix(limit)
            .map { $0 }
    }

    /// Returns the most recently recorded load for the requested rep count.
    /// Exact history is authoritative for the next editor default: it must not
    /// be converted into a plate-rounded estimate merely because the cached
    /// suggestion was built before the repository finished refreshing.
    public static func exactHistoricalWeight(targetReps: Int,
                                             history: [SetSample]) -> Double? {
        guard targetReps > 0 else { return nil }
        return history
            .filter { !$0.isWarmup && $0.reps == targetReps && $0.weight > 0 }
            .max { $0.date < $1.date }?
            .weight
    }

    /// Prescription line for a planned movement, resolved from the plan. A flexible
    /// template launched with a chosen rep scheme shows that ladder; a coach
    /// prescription also carries a working load.
    public static func prescription(for name: String, session: WorkoutSession,
                                    plan: WorkoutPlan?, unit: MeasurementUnitPreference) -> String? {
        let chosen = session.plannedRepLadder
        if let item = plan?.items.first(where: { $0.movement == name }) {
            let ladder = chosen.isEmpty ? nil : chosen
            let line = Format.prescription(item, ladder: ladder, unit: unit)
            return line.isEmpty ? nil : line
        }
        guard !chosen.isEmpty else { return nil }
        var line = chosen.map(String.init).joined(separator: "-") + " reps"
        if isPrescribedMovement(name, session: session), session.prescribedLoadKg > 0 {
            line += " @ \(Format.weight(session.prescribedLoadKg, unit: unit))"
        }
        return line
    }

    /// The owner's explicit plan for this movement, formatted for the expanded
    /// live exercise card. Returns nil when the session carries no planned sets.
    public static func plannedSetsLine(session: WorkoutSession,
                                       exerciseName: String,
                                       unit: MeasurementUnitPreference) -> String? {
        if let sets = session.explicitPlannedSets(forPerformerID: nil,
                                                   exerciseName: exerciseName) {
            return WorkoutPlanPrescriptionFormatting.line(sets,
                                                          exerciseName: exerciseName,
                                                          unit: unit)
        }
        // An ad-hoc movement follows the workout-wide Rep Scheme. Show that
        // scheme as its plan line even before the first set is logged.
        guard let ladder = effectiveLadder(session: session) else { return nil }
        return ladder.map(String.init).joined(separator: "-") + " reps"
    }

    /// Default reps for the set at `setIndex`: the ladder rung if any, else a
    /// pattern guess from history, else the last-logged reps, else 5. Inputs are
    /// assembled by the view so the pattern-guess path is unit-testable.
    public static func plannedReps(ladder: [Int]?,
                                   setIndex: Int,
                                   currentSessionReps: [Int],
                                   priorSessionLadders: [[Int]],
                                   lastLoggedReps: Int?) -> Int {
        if let ladder, setIndex < ladder.count, ladder[setIndex] > 0 {
            return ladder[setIndex]
        }
        if setIndex > 0,
           let guess = RepPattern.guess(setIndex: setIndex,
                                        currentSessionReps: currentSessionReps,
                                        priorSessionLadders: priorSessionLadders) {
            return guess
        }
        return lastLoggedReps ?? 5
    }

    /// Parse a weight-entry string into canonical kilograms, optionally plate-rounded.
    public static func canonicalKg(input: String, unit: MeasurementUnitPreference,
                                   plateRounding: Bool) -> Double {
        let parsed = Double(input) ?? 0
        var kg = WorkoutMath.canonical(parsed, from: unit)
        if plateRounding { kg = UnitEntry.plateRounded(kg: kg, unit: unit) }
        return kg
    }

    /// Round only inferred loads before they reach the editor. Explicit plan
    /// loads remain exact; inferred pounds use the field-tested 5 lb increment
    /// and inferred kilograms use the matching 2.5 kg increment.
    public static func roundedInferredWeightKg(_ kg: Double,
                                               unit: MeasurementUnitPreference,
                                               basis: PerformerSetPlanner.WeightBasis) -> Double {
        guard kg > 0 else { return 0 }
        switch basis {
        case .explicitPlan, .ownerPlan, .currentSession:
            return kg
        case .lastWorkingSet, .exactHistory, .priorHistory:
            // A repeated historical load is authoritative. Machines, cables,
            // and dumbbells commonly use fractional increments that must survive
            // autofill exactly as logged.
            return kg
        case .estimatedHistory:
            let display = WorkoutMath.display(kg, in: unit)
            let increment = unit == .pounds ? 5.0 : 2.5
            return WorkoutMath.canonical((display / increment).rounded() * increment, from: unit)
        case .none:
            return 0
        }
    }
}
