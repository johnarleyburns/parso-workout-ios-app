import Foundation

/// Adapts the evidence-annotated routine library published by
/// free-exercise-db++ v1.21+ into the app's stable `WorkoutPlan` value type.
///
/// free-exercise-db++ owns the routine definitions, exercise IDs, evidence
/// claims, and citations. Cadence keeps only the local presentation types and
/// the shared citation UI. Published `planId` values are persisted in
/// `WorkoutSession.planKey`, so this adapter must preserve them exactly.
public enum StrengthRoutineLibrary {
    /// The bundled DB++ routine library, or nil when the resource cannot load.
    public static let library: DBPPRoutineLibrary? = try? DBPPRoutineLibrary.bundled()

    public static let routines: [DBPPReferenceRoutine] = library?.routines ?? []

    /// Local plans in the order published by DB++, with DB++ exercise IDs
    /// resolved to the app's canonical movement names.
    public static let plans: [WorkoutPlan] = {
        guard let library else { return [] }
        let schemes = schemeSelections(in: library)
        return library.plans.compactMap { plan in
            convert(plan, flexible: schemes[plan.planId] == "choose_at_start")
        }
    }()

    public static func plan(for id: String) -> WorkoutPlan? {
        plans.first { $0.id == id }
    }

    public static func routine(forPlanID id: String) -> DBPPReferenceRoutine? {
        routines.first { routine in
            routine.plans.contains { $0.planId == id }
        }
    }

    /// Resolves a DB++ exercise ID to the app's canonical built-in name. DB++
    /// owns the IDs; the app's curated catalog is the display layer.
    static func movementName(for exerciseID: String) -> String? {
        if let template = ExerciseLibrary.starter.first(where: {
            $0.sourceExerciseID == exerciseID
        }) {
            return template.name
        }
        // Defensive fallback for a future DB++ record that has not yet been
        // mirrored into the local template cache. The source name is still a
        // real exercise name; the catalog-integrity test flags the gap.
        return TrainingEngineBridge.exerciseRecords.first {
            $0.exerciseId == exerciseID
        }?.name
    }

    private static func schemeSelections(in library: DBPPRoutineLibrary) -> [String: String] {
        var result: [String: String] = [:]
        for routine in library.routines {
            for reference in routine.plans {
                result[reference.planId] = reference.schemeSelection
            }
        }
        return result
    }

    private static func convert(_ plan: DBPPWorkoutPlan,
                                flexible: Bool) -> WorkoutPlan? {
        // The local WorkoutPlan is a single session. DB++ reference routines
        // currently publish one session per plan; use the first if a future
        // plan adds phases.
        let prescriptions = plan.sessions.first?.exercises.sorted {
            ($0.order ?? 0) < ($1.order ?? 0)
        } ?? []
        let items = prescriptions.enumerated().compactMap { index, prescription -> PlanItem? in
            guard let exerciseID = prescription.exerciseId,
                  let movement = movementName(for: exerciseID) else { return nil }
            return PlanItem(
                id: index,
                movement: movement,
                reps: integer(prescription.reps),
                targetSets: integer(prescription.sets),
                note: prescription.notes,
                loadPercentage: percentage(prescription.progression))
        }
        guard !items.isEmpty else { return nil }
        return WorkoutPlan(
            id: plan.planId,
            name: plan.name ?? plan.planId,
            source: .strengthPreset,
            scheme: .strength,
            items: items,
            notes: plan.notes,
            flexibleScheme: flexible)
    }

    private static func integer(_ value: DBPPJSONValue?) -> Int? {
        switch value {
        case .number(let number)?:
            return Int(number.rounded())
        case .object(let object)?:
            for key in ["target", "min", "max"] {
                if case .number(let number)? = object[key] {
                    return Int(number.rounded())
                }
            }
            return nil
        default:
            return nil
        }
    }

    private static func percentage(_ value: DBPPJSONValue?) -> Double? {
        guard case .object(let object)? = value,
              case .string(let type)? = object["type"],
              type == "percentage_1rm",
              case .object(let parameters)? = object["parameters"],
              case .number(let percentage)? = parameters["percentage"] else {
            return nil
        }
        return percentage / 100
    }
}
