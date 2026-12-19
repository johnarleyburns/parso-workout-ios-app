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
        let scale = min(max(typeScale, 0.75), 3.0)
        let width = max(0, containerWidth)
        let padding = width < 340 ? 14.0 : 16.0
        let spacing = 8.0
        let lines = rationaleLineCount(containerWidth: width,
                                       isAccessibilitySize: isAccessibilitySize,
                                       localeIdentifier: localeIdentifier)
        let headerHeight = max(minimumHeaderHeight, ceil(18.0 * scale + 26.0))
        let previewHeight = max(activityIconSize, ceil(39.0 * scale))
        let rationaleHeight = ceil(Double(lines) * 21.0 * scale)
        let conditionsHeight = max(21.0, ceil(21.0 * scale))
        let actionHeight = max(primaryActionHeight, ceil(24.0 * scale + 24.0))
        let primaryHeight = padding * 2 + headerHeight + previewHeight
            + rationaleHeight + conditionsHeight + actionHeight + spacing * 4
        let secondaryHeight = max(minimumSecondaryHeight,
                                  ceil(isAccessibilitySize
                                       ? 39.0 * scale + 36.0
                                       : 20.0 * scale + 55.0))
        return HomeCoachSlotMetrics(
            containerWidth: width,
            primaryHeight: primaryHeight,
            secondaryHeight: secondaryHeight,
            padding: padding,
            spacing: spacing,
            headerHeight: headerHeight,
            previewHeight: previewHeight,
            rationaleHeight: rationaleHeight,
            rationaleLines: lines,
            conditionsHeight: conditionsHeight,
            actionHeight: actionHeight,
            activityIconSize: activityIconSize)
    }

    /// Bounded localized templates: default copy fits two rationale lines;
    /// compact widths, accessibility sizes and German use a third line so core
    /// facts are never truncated or shrunk.
    public static func rationaleLineCount(containerWidth: Double,
                                          isAccessibilitySize: Bool,
                                          localeIdentifier: String) -> Int {
        if isAccessibilitySize { return 3 }
        if containerWidth < 340 { return 3 }
        let lowered = localeIdentifier.lowercased()
        if lowered.hasPrefix("de") { return 3 }
        return 2
    }
}
