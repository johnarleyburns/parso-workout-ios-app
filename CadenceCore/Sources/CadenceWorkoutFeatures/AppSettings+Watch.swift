import CadenceCore
import Foundation

extension AppSettings {
    /// The settings the iPhone sends to the Watch. Partner names and the heart rate
    /// zones are added when the message is built.
    public var watchPreferences: WatchSync.Preferences {
        WatchSync.Preferences(
            unit: unit,
            distanceUnit: distanceUnit,
            intervalColorBlind: intervalColorBlind,
            restSeconds: restSeconds,
            warmupMinutes: warmupMinutes,
            cooldownMinutes: cooldownMinutes,
            workoutSounds: workoutSounds,
            spokenCues: spokenCues,
            showStrengthEffort: showStrengthEffort,
            intervalProtocolID: lastIntervalProtocolID)
    }
}
