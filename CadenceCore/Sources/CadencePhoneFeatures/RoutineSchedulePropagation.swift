import Foundation

/// What the user chose when saving an edited routine that already has
/// scheduled instances on the calendar.
public enum RoutineSchedulePropagationChoice: Equatable, Sendable {
    case updateScheduledInstances
    case keepExisting
}

/// Preflight description for the routine-edit confirmation. A nil request
/// means there is nothing scheduled to ask about, so saving stays one tap.
public struct RoutineSchedulePropagationRequest: Equatable, Sendable {
    public let scheduledInstanceCount: Int

    public init(scheduledInstanceCount: Int) {
        self.scheduledInstanceCount = max(0, scheduledInstanceCount)
    }

    public var requiresPrompt: Bool { scheduledInstanceCount > 0 }
}

public enum RoutineSchedulePropagationPolicy {
    /// Returns a prompt request only when at least one visible schedule matches
    /// the edited routine.
    public static func request(forScheduledInstanceCount count: Int)
    -> RoutineSchedulePropagationRequest? {
        count > 0 ? RoutineSchedulePropagationRequest(scheduledInstanceCount: count) : nil
    }

    /// Propagation is always an explicit opt-in; "Keep Existing" leaves every
    /// scheduled row's title, payload, dates, repeats, and exceptions untouched.
    public static func shouldUpdateSchedules(for choice: RoutineSchedulePropagationChoice) -> Bool {
        choice == .updateScheduledInstances
    }
}
