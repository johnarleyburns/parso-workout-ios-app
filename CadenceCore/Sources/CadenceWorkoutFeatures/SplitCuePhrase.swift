import CadenceCore
import CadenceFeatures
import Foundation

public enum SplitCuePhrase {
    /// "Mile 2. 8 minutes, 32 seconds."
    public static func spoken(_ cue: SplitCue) -> String {
        let time = spokenTime(cue.seconds)
        switch cue.unit {
        case .miles: return String(localized: "Mile \(cue.index). \(time).", bundle: FeatureLocalization.bundle)
        case .kilometers: return String(localized: "Kilometer \(cue.index). \(time).", bundle: FeatureLocalization.bundle)
        }
    }

    /// "Goal reached in 24 minutes, 10 seconds."
    public static func spoken(_ cue: GoalCueTracker.Cue, movingSeconds: TimeInterval) -> String {
        switch cue {
        case .halfway: return String(localized: "Halfway to your goal.", bundle: FeatureLocalization.bundle)
        case .reached:
            return String(localized: "Goal reached in \(spokenTime(movingSeconds)).", bundle: FeatureLocalization.bundle)
        }
    }

    /// "Mile 2 · 8:32"
    public static func written(_ cue: SplitCue) -> String {
        let time = Format.duration(cue.seconds)
        switch cue.unit {
        case .miles: return String(localized: "Mile \(cue.index) · \(time)", bundle: FeatureLocalization.bundle)
        case .kilometers: return String(localized: "Km \(cue.index) · \(time)", bundle: FeatureLocalization.bundle)
        }
    }

    static func spokenTime(_ seconds: TimeInterval) -> String {
        #if os(Linux)
        return Format.duration(seconds)
        #else
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .full
        return formatter.string(from: seconds.rounded()) ?? Format.duration(seconds)
        #endif
    }
}
