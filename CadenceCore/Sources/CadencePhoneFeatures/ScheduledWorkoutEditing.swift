import CadenceCore
import CadenceWorkoutFeatures
import Foundation

/// Editable value model for the Calendar scheduled-workout editor. Decodes a
/// stored payload into its full strength, cardio, or yoga content and
/// re-encodes it after edits while preserving routine provenance.
public struct CalendarEditableWorkout: Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case strength(plan: EditablePlan, routineID: UUID?)
        case cardio(type: CardioType)
        case yoga(payload: CustomYogaRoutinePayload, routineID: String?)
    }

    public var title: String
    public var content: Content

    public init(title: String, payloadData: Data, payloadVersion: Int) throws {
        let payload = try ScheduledWorkoutStore.decodePayload(payloadData, version: payloadVersion)
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if let yoga = payload.yogaRoutinePayload {
            self.title = trimmedTitle.isEmpty ? yoga.title : trimmedTitle
            self.content = .yoga(payload: yoga, routineID: payload.yogaRoutineID)
        } else if let cardio = payload.cardioType() {
            self.title = trimmedTitle.isEmpty ? payload.title : trimmedTitle
            self.content = .cardio(type: cardio)
        } else {
            let plan = payload.editablePlan()
            self.title = trimmedTitle.isEmpty ? plan.title : trimmedTitle
            self.content = .strength(plan: plan, routineID: payload.customRoutineID)
        }
    }

    public init(title: String, content: Content) {
        self.title = title
        self.content = content
    }

    public var strengthPlan: EditablePlan? {
        get { if case .strength(let plan, _) = content { return plan } else { return nil } }
        set {
            guard let newValue, case .strength(_, let routineID) = content else { return }
            content = .strength(plan: newValue, routineID: routineID)
        }
    }

    public var cardioType: CardioType? {
        get { if case .cardio(let type) = content { return type } else { return nil } }
        set {
            guard let newValue, case .cardio = content else { return }
            content = .cardio(type: newValue)
        }
    }

    public var yogaPayload: CustomYogaRoutinePayload? {
        get { if case .yoga(let payload, _) = content { return payload } else { return nil } }
        set {
            guard let newValue, case .yoga(_, let routineID) = content else { return }
            content = .yoga(payload: newValue, routineID: routineID)
        }
    }

    public var payloadData: Data? {
        switch content {
        case .strength(var plan, let routineID):
            plan.title = title
            return try? ScheduledWorkoutStore.encode(plan, customRoutineID: routineID)
        case .cardio(let type):
            return try? ScheduledWorkoutStore.encode(cardioType: type, title: title)
        case .yoga(var payload, let routineID):
            payload.title = title
            return try? ScheduledWorkoutStore.encode(yogaPayload: payload,
                                                     routineID: routineID)
        }
    }

    public var defaultDurationMinutes: Int? {
        switch content {
        case .strength(let plan, _):
            return WorkoutDurationEstimator.estimate(plan: plan, workSecondsSamples: [])?.minutes
        case .yoga(let payload, _):
            let seconds = payload.steps.reduce(0) { $0 + max(1, $1.holdSeconds) }
            return seconds > 0 ? ScheduledWorkoutDefaults.yogaMinutes(plannedDurationSeconds: seconds) : nil
        case .cardio:
            return nil
        }
    }
}
