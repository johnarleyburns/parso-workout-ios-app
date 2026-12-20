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
    public static let stackedLegendBandHeight: Double = 183
    public static let stackedLegendWidthThreshold: Double = 300
    public static let expandedSectionOrder: [ExpandedSection] = [
        .header, .photos, .muscles, .previousPerformance, .savedSets, .setEntry
    ]

    /// Two equal photo columns at every supported width. At the 390 pt
    /// reference card (358 pt after the 16 pt page inset) each column is
    /// 161 × ~107 pt.
    public static func photoPair(cardWidth: Double) -> ExercisePhotoPairLayout {
        let width = max(0, cardWidth)
        let inner = max(0, width - innerGutter * 2)
        let column = max(0, (inner - photoSpacing) / 2)
        return ExercisePhotoPairLayout(
            cardWidth: width,
            innerGutter: innerGutter,
            spacing: photoSpacing,
            columnWidth: column,
            columnHeight: column / photoAspectRatio,
            preservesBothColumns: true)
    }

    /// At accessibility sizes (or very narrow available widths) the role
    /// legend moves underneath the silhouette pair and the band reserves the
    /// taller height synchronously.
    public static func muscleBand(availableWidth: Double,
                                  isAccessibilitySize: Bool) -> MuscleCoverageBandLayout {
        let stacked = isAccessibilitySize || availableWidth < stackedLegendWidthThreshold
        return MuscleCoverageBandLayout(
            height: stacked ? stackedLegendBandHeight : muscleBandHeight,
            placesLegendBelow: stacked)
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
                            scale: Double,
                            customPhotoCount: Int = 0) -> String {
        // Quantize to whole points and whole display scale for cache identity.
        // GeometryReader can report tiny sub-pixel width/height changes between
        // layout passes; raw doubles in `.task(id:)` would restart the image
        // load forever and leave photo slots permanently blank.
        let width = max(1, Int(pointWidth.rounded()))
        let height = max(1, Int(pointHeight.rounded()))
        let scaleValue = max(1, Int(scale.rounded()))
        return [
            "slot=\(slotID)",
            "exercise=\(exerciseID?.uuidString ?? "-")",
            "image=\(imageName ?? "-")",
            "rev=\(assetRevision)",
            "custom=\(customPhotoCount)",
            "pos=\(position)",
            "pt=\(width)x\(height)",
            "scale=\(scaleValue)"
        ].joined(separator: "|")
    }
}
