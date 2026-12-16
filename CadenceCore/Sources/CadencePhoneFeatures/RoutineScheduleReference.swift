import CadenceCore
import Foundation

/// Resolves the reusable routine/workout identity carried by a schedule
/// payload. Built-in strength routines without a catalog id in the payload use
/// a normalized title fallback; custom strength/yoga routines keep their UUID
/// or custom plan id, and cardio keeps its activity type.
public enum RoutineReferenceResolver {
    public static func reference(for payload: ScheduledWorkoutPayload) -> RoutineReference {
        if payload.isYoga {
            let raw = payload.yogaRoutineID?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let lowered = raw.lowercased()
            if lowered.hasPrefix(CustomYogaRoutineFactory.planIDPrefix) {
                return RoutineReference(kind: .yogaCustom, identifier: lowered)
            }
            let identifier = lowered.isEmpty ? normalized(payload.title) : lowered
            return RoutineReference(kind: .yogaBuiltIn, identifier: identifier)
        }
        if let cardio = payload.cardioTypeRaw, !cardio.isEmpty {
            return RoutineReference(kind: .cardio, identifier: cardio.lowercased())
        }
        if let custom = payload.customRoutineID {
            return RoutineReference(kind: .strengthCustom,
                                    identifier: custom.uuidString.lowercased())
        }
        if payload.source == .personalized {
            return RoutineReference(kind: .personalized,
                                    identifier: normalized(payload.title))
        }
        return RoutineReference(kind: .strengthBuiltIn,
                                identifier: normalized(payload.title))
    }

    public static func reference(payloadData: Data, payloadVersion: Int) -> RoutineReference? {
        guard let payload = try? ScheduledWorkoutStore.decodePayload(
            payloadData, version: payloadVersion) else { return nil }
        return reference(for: payload)
    }

    private static func normalized(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.isEmpty ? "workout" : trimmed
    }
}

extension ScheduledWorkoutPayload {
    /// Routine identity is separate from the schedule row and survives routine
    /// edits because the schedule keeps its frozen execution snapshot too.
    public var routineReference: RoutineReference {
        RoutineReferenceResolver.reference(for: self)
    }
}
