import Foundation

/// Height policy for the add/edit set sheet. The old detent sat almost a
/// full screen tall (`maxDetentValue - 72`), leaving a large empty gap between
/// Reps and Log. This fits the observed editor stack (header + weight + reps +
/// footer) with a normal section gap, while still yielding to smaller screens.
public enum SetEditorSheetMetrics {
    public static let minimumHeight: Double = 420
    public static let maximumHeight: Double = 600
    /// Slightly taller than the first pass so the bodyweight caption row still
    /// fits above the Log button without returning to near-full-height.
    public static let viewportFraction: Double = 0.64
    /// Extra room for the partner selector label and its Change button.
    public static let partnerExtraHeight: Double = 96

    public static func preferredHeight(maxDetent: Double, extra: Double = 0) -> Double {
        let extra = max(0, extra)
        guard maxDetent.isFinite, maxDetent > 0 else { return minimumHeight + extra }
        let base = min(max(minimumHeight, maxDetent * viewportFraction), maximumHeight)
        return base + extra
    }
}
