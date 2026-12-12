import CadenceCore
import CadenceFeatures
import Foundation
import CadenceWorkoutFeatures

public struct WeeklyIntentRingDisplay: Equatable, Sendable {
    public let normalizedProgress: Double
    public let tintRole: WeeklySetTintRole
    public let valueText: String
    public let accessibilityLabel: String
    public let accessibilityValue: String
    /// Optional second line under the value. Muscle coverage uses "at target"
    /// so a count of muscles is not read as a set goal.
    public let captionText: String?

    public init(normalizedProgress: Double, tintRole: WeeklySetTintRole,
                valueText: String, accessibilityLabel: String, accessibilityValue: String,
                captionText: String? = nil) {
        self.normalizedProgress = normalizedProgress
        self.tintRole = tintRole
        self.valueText = valueText
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityValue = accessibilityValue
        self.captionText = captionText
    }
}

public struct WeeklyIntentDisplay: Equatable, Sendable {
    public let strengthRing: WeeklyIntentRingDisplay
    public let cardioRing: WeeklyIntentRingDisplay
    public let yogaRing: WeeklyIntentRingDisplay

    public init(strengthRing: WeeklyIntentRingDisplay, cardioRing: WeeklyIntentRingDisplay,
                yogaRing: WeeklyIntentRingDisplay) {
        self.strengthRing = strengthRing
        self.cardioRing = cardioRing
        self.yogaRing = yogaRing
    }
}

/// Glanceable weekly rings: strength sets (never days per week) and cardio minutes.
public enum WeeklyIntentPresenter {
    public static func make(strength: HomeDashboardState.Progress,
                            cardio: HomeDashboardState.Progress,
                            yoga: HomeDashboardState.Progress = .init(
                                completed: 0, target: 150, displayText: "0/150 min", normalized: 0),
                            coverage: HomeDashboardState.MuscleCoverage? = nil,
                            setsPerMuscleGoal: Int = 12) -> WeeklyIntentDisplay {
        let strengthRing: WeeklyIntentRingDisplay
        if let coverage {
            // The ring answers "how many muscles are at target?" rather than
            // "how many credited sets did I accumulate?". Map the count back
            // onto the absolute strength bands using the user's set goal.
            let tintValue = Double(coverage.atTarget) * Double(max(1, setsPerMuscleGoal))
            strengthRing = ring(completed: Double(coverage.atTarget),
                                target: Double(coverage.target),
                                valueText: coverage.displayText,
                                label: {
                                    #if os(Linux)
                                    "Muscles at target"
                                    #else
                                    String(localized: "Muscles at target", bundle: FeatureLocalization.bundle)
                                    #endif
                                }(),
                                tint: WeeklyActivityColor.strength(tintValue),
                                captionText: {
                                    #if os(Linux)
                                    "at target"
                                    #else
                                    String(localized: "at target", bundle: FeatureLocalization.bundle)
                                    #endif
                                }())
        } else {
            strengthRing = ring(completed: strength.completed, target: strength.target,
                                valueText: strength.displayText,
                                label: {
                                    #if os(Linux)
                                    "Weekly strength sets"
                                    #else
                                    String(localized: "Weekly strength sets", bundle: FeatureLocalization.bundle)
                                    #endif
                                }(),
                                tint: WeeklyActivityColor.strength(strength.completed))
        }
        return WeeklyIntentDisplay(
            strengthRing: strengthRing,
            cardioRing: ring(completed: cardio.completed, target: cardio.target,
                             valueText: cardio.displayText,
                             label: {
                                 #if os(Linux)
                                 "Weekly cardio minutes"
                                 #else
                                 String(localized: "Weekly cardio minutes", bundle: FeatureLocalization.bundle)
                                 #endif
                             }(),
                             tint: WeeklyActivityColor.cardio(cardio.completed)),
            yogaRing: ring(completed: yoga.completed, target: yoga.target,
                           valueText: yoga.displayText,
                           label: {
                               #if os(Linux)
                               "Weekly yoga minutes"
                               #else
                               String(localized: "Weekly yoga minutes", bundle: FeatureLocalization.bundle)
                               #endif
                           }(),
                           tint: WeeklyActivityColor.yoga(yoga.completed)))
    }

    private static func ring(completed: Double, target: Double, valueText: String,
                             label: String, tint: WeeklySetTintRole,
                             captionText: String? = nil) -> WeeklyIntentRingDisplay {
        let raw = target > 0 ? completed / target : 0
        let normalized = raw.isFinite ? min(max(raw, 0), 1) : 0
        return WeeklyIntentRingDisplay(normalizedProgress: normalized, tintRole: tint,
                                       valueText: valueText, accessibilityLabel: label,
                                       accessibilityValue: valueText, captionText: captionText)
    }
}
