import CadenceCore
import Foundation

/// The cool-down length planned for the running strength workout. Kept apart
/// from `WorkoutSession.cooldownSeconds`, which records only time actually
/// spent: storing the plan there showed a cool-down that never happened.
public struct PlannedCooldownStore {
    private let defaults: DefaultsStoring
    private static let sessionKey = "strength.plannedCooldown.sessionID"
    private static let minutesKey = "strength.plannedCooldown.minutes"
    /// Used when neither the plan nor Settings has a length.
    public static let fallbackMinutes = 5

    public init(defaults: DefaultsStoring = UserDefaults.standard) { self.defaults = defaults }

    public func save(minutes: Int, sessionID: UUID) {
        defaults.set(sessionID.uuidString, forKey: Self.sessionKey)
        defaults.set(minutes, forKey: Self.minutesKey)
    }

    /// Length offered for this session: its plan, then Settings, then 5 minutes.
    public func offeredMinutes(sessionID: UUID, settingsMinutes: Int) -> Int {
        if defaults.string(forKey: Self.sessionKey) == sessionID.uuidString {
            let planned = defaults.integer(forKey: Self.minutesKey)
            if planned > 0 { return planned }
        }
        return settingsMinutes > 0 ? settingsMinutes : Self.fallbackMinutes
    }
}
