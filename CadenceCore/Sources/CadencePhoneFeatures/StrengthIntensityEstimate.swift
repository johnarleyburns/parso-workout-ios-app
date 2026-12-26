import CadenceCore
import Foundation

/// The intensity picked for a strength workout without heart rate. Kept with the
/// workout's id, so it survives the app being closed, and applied when it ends.
public enum StrengthIntensityEstimate {
    static let key = "activeStrength.estimatedIntensity"

    public static func set(_ intensity: EstimatedCardioIntensity?, for sessionID: UUID,
                           defaults: DefaultsStoring = UserDefaults.standard) {
        guard let intensity else { defaults.removeObject(forKey: key); return }
        defaults.set([sessionID.uuidString, intensity.rawValue], forKey: key)
    }

    /// Measured heart rate and hand-entered minutes always win.
    static func apply(to session: WorkoutSession, defaults: DefaultsStoring) {
        guard let saved = defaults.stringArray(forKey: key), saved.count == 2, saved[0] == session.id.uuidString,
              let intensity = EstimatedCardioIntensity(rawValue: saved[1]) else { return }
        defaults.removeObject(forKey: key)
        guard session.hrSamplePoints.isEmpty, session.intensitySummary == nil else { return }
        session.intensitySummary = intensity.minuteSummary(duration: session.duration)
    }
}
