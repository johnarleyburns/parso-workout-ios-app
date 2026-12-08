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

    public init(strengthRing: WeeklyIntentRingDisplay, cardioRing: WeeklyIntentRingDisplay) {
        self.strengthRing = strengthRing
        self.cardioRing = cardioRing
    }
}

/// Glanceable weekly rings: strength sets (never days per week) and cardio minutes.
public enum WeeklyIntentPresenter {
    public static func make(strength: HomeDashboardState.Progress,
                            cardio: HomeDashboardState.Progress,
                            coverage: HomeDashboardState.MuscleCoverage? = nil) -> WeeklyIntentDisplay {
        let strengthRing: WeeklyIntentRingDisplay
        if let coverage {
            // The ring now answers "how many muscles are at target?" rather than
            // "how many credited sets did I accumulate against 20 × 12?".
            // Convert the coverage fraction onto the same absolute strength
            // band the palette already uses (0…16 × 12) so the tint and fill
            // cannot disagree.
            let tintValue = coverage.normalized * Double(MuscleGroup.defaultTargeted.count)
                * WeeklySetProgress.maximum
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
                             tint: WeeklyActivityColor.cardio(cardio.completed)))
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
