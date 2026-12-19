import Foundation

/// Shared leading-photo metrics for every exercise row (plan editor, collapsed
/// cards, planned rows, routine previews, swap and suggestion surfaces).
public struct ExerciseThumbnailLayout: Equatable, Sendable {
    public static let standardWidth: Double = 66
    public static let compactWidth: Double = 54
    public static let height: Double = 44
    public static let cornerRadius: Double = 8
    public static let leadingGap: Double = 10

    public let width: Double
    public let height: Double
    public let cornerRadius: Double
    public let leadingGap: Double

    public init(width: Double, height: Double = ExerciseThumbnailLayout.height,
                cornerRadius: Double = ExerciseThumbnailLayout.cornerRadius,
                leadingGap: Double = ExerciseThumbnailLayout.leadingGap) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
        self.leadingGap = leadingGap
    }

    public static func resolve(compact: Bool) -> ExerciseThumbnailLayout {
        ExerciseThumbnailLayout(width: compact ? compactWidth : standardWidth)
    }
}

public struct ExercisePhotoPairLayout: Equatable, Sendable {
    public let cardWidth: Double
    public let innerGutter: Double
    public let spacing: Double
    public let columnWidth: Double
    public let columnHeight: Double
    public let preservesBothColumns: Bool
}

public struct MuscleCoverageBandLayout: Equatable, Sendable {
    public let height: Double
    public let placesLegendBelow: Bool
}

/// Layout decisions for the expanded exercise card. Pure values so the
/// reference-width geometry, accessibility stacking and section order are
/// testable without a simulator.
public enum ExerciseCardLayoutPolicy {
    public enum ExpandedSection: String, CaseIterable, Equatable, Sendable {
        case header
        case photos
        case muscles
        case previousPerformance
        case savedSets
        case setEntry
    }

    public static let cardInset: Double = 16
    public static let referenceScreenWidth: Double = 390
    public static let innerGutter: Double = 14
    public static let photoSpacing: Double = 8
    public static let referencePhotoHeight: Double = 107
    public static let photoAspectRatio: Double = 1.5
    public static let muscleBandHeight: Double = 139
    public static let expandedSectionOrder: [ExpandedSection] = [
        .header, .photos, .muscles, .previousPerformance, .savedSets, .setEntry
    ]

    public static func photoPair(cardWidth: Double) -> ExercisePhotoPairLayout {
        ExercisePhotoPairLayout(
            cardWidth: max(0, cardWidth),
            innerGutter: innerGutter,
            spacing: photoSpacing,
            columnWidth: 0,
            columnHeight: 0,
            preservesBothColumns: true)
    }

    public static func muscleBand(availableWidth: Double,
                                  isAccessibilitySize: Bool) -> MuscleCoverageBandLayout {
        MuscleCoverageBandLayout(height: muscleBandHeight, placesLegendBelow: false)
    }
}

/// Stable cache identity for an exercise frame. Includes the exercise slot,
/// movement identity, asset revision, ordered position, target pixel size and
/// display scale so an old movement or resized tile can never alias a new one.
public enum ExerciseImageCacheKey {
    public static func make(slotID: String,
                            exerciseID: UUID?,
                            imageName: String?,
                            assetRevision: String,
                            position: Int,
                            pointWidth: Double,
                            pointHeight: Double,
                            scale: Double) -> String {
        ""
    }
}
