import Foundation

/// Synchronously resolved slot metrics for Today's Coach Says card and its
/// secondary strip. Every presentation state uses the same metrics for a given
/// width, locale and Dynamic Type environment so loading -> loaded -> weather
/// updates never move the card bottom, secondary slot or first launcher row.
public struct HomeCoachSlotMetrics: Equatable, Sendable {
    public let containerWidth: Double
    public let primaryHeight: Double
    public let secondaryHeight: Double
    public let padding: Double
    public let spacing: Double
    public let headerHeight: Double
    public let previewHeight: Double
    public let rationaleHeight: Double
    public let rationaleLines: Int
    public let conditionsHeight: Double
    public let actionHeight: Double
    public let activityIconSize: Double
}

public enum HomeCoachLayout {
    public static let referenceCardWidth: Double = 358
    public static let referencePrimaryHeight: Double = 265
    public static let referenceSecondaryHeight: Double = 75
    public static let primaryActionHeight: Double = 48
    public static let activityIconSize: Double = 46
    public static let minimumHeaderHeight: Double = 44
    public static let minimumSecondaryHeight: Double = 75

    public static func metrics(containerWidth: Double,
                               typeScale: Double,
                               isAccessibilitySize: Bool,
                               localeIdentifier: String) -> HomeCoachSlotMetrics {
        HomeCoachSlotMetrics(
            containerWidth: containerWidth,
            primaryHeight: 0,
            secondaryHeight: 0,
            padding: 0,
            spacing: 0,
            headerHeight: 0,
            previewHeight: 0,
            rationaleHeight: 0,
            rationaleLines: 0,
            conditionsHeight: 0,
            actionHeight: 0,
            activityIconSize: 0)
    }
}
