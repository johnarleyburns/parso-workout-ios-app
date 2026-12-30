import Foundation
import CadenceCore

/// How the Watch's direct Bluetooth strap relates to its own wrist sensor.
public enum WatchStrapPolicy {
    public enum Link: Equatable, Sendable { case off, searching, connected, disconnected }

    /// A connected strap replaces the wrist. Until it connects, and whenever it
    /// drops out or goes silent, the wrist keeps measuring, so choosing a strap
    /// never costs readings.
    public static func usesWrist(source: HRSource, isStrapConnected: Bool,
                                 lastStrapReadingAt: Date? = nil, now: Date = Date()) -> Bool {
        guard source == .bluetooth, isStrapConnected else { return true }
        guard let lastStrapReadingAt else { return false }
        return now.timeIntervalSince(lastStrapReadingAt) >= LiveHeartRateFreshness.oldAfter
    }

    /// What the start page's row shows.
    /// `isLost` covers a strap that dropped out and Bluetooth that is off or refused.
    public static func link(source: HRSource, isStrapConnected: Bool, isLost: Bool) -> Link {
        guard source == .bluetooth else { return .off }
        if isStrapConnected { return .connected }
        return isLost ? .disconnected : .searching
    }

    /// Radio waves do not travel through water, so a swim uses the wrist.
    public static func offersStrap(for kind: WorkoutConfigurationSpec.CardioKind) -> Bool {
        kind != .swim
    }

    /// A strap found on a start page is let go when the page is left without a workout.
    public static func shouldRelease(startPagesShown: Int, isWorkoutRunning: Bool) -> Bool {
        startPagesShown <= 0 && !isWorkoutRunning
    }
}
