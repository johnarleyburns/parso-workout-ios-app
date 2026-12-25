import Foundation

/// Shared rules for the Watch toolbar title ticker: titles wider than the
/// leading toolbar space scroll instead of running into the system clock.
public enum WatchTickerPresentation {
    public static let speed: Double = 28
    public static let gap: Double = 16
    public static let toolbarWidth: Double = 104
    public static let toolbarBackWidth: Double = 80
    public static let toolbarTrailingWidth: Double = 74
    public static let toolbarBackTrailingWidth: Double = 46

    /// Active Yoga pose name: a little narrower than a normal title.
    public static let poseNameWidth: Double = 96
    /// Left margin plus the space the system clock keeps on the right.
    public static let clockRowMargins: Double = 8 + 56

    /// Ticker width that always ends just left of the clock, on any case size.
    public static func clockRowWidth(screenWidth: Double) -> Double {
        max(60, min(poseNameWidth, screenWidth - clockRowMargins))
    }

    /// The clock's row is about 15% of the screen on every Watch size. A
    /// navigation bar makes the reported inset taller; the title must not follow.
    public static func clockRowHeight(reportedInset: Double, screenHeight: Double) -> Double {
        guard screenHeight > 0 else { return reportedInset }
        return min(reportedInset, screenHeight * 0.15)
    }

    /// Baseline of the system clock, measured from the top of the screen:
    /// 31 pt on the 248 pt tall 46 mm screen, and in proportion on the others.
    public static func clockBaseline(screenHeight: Double) -> Double {
        screenHeight * 0.125
    }

    /// How far a page starts below (positive) or above (negative) the top of the
    /// screen. The limit only guards against a page still sliding in.
    public static func titleDrop(pageTop: Double) -> Double {
        min(120, max(-120, pageTop))
    }

    public static func needsScroll(textWidth: Double, available: Double) -> Bool {
        textWidth > available + 0.5
    }

    /// Horizontal offset for a ticker at `elapsed` seconds. Starts at 0, moves
    /// left at `speed`, and loops after the text plus `gap`. With
    /// `alwaysScroll`, short labels use the visible width as their travel so
    /// they still scroll instead of returning a zero offset.
    public static func offset(elapsed: Double, textWidth: Double,
                              available: Double, alwaysScroll: Bool = false) -> Double {
        guard alwaysScroll || needsScroll(textWidth: textWidth, available: available) else { return 0 }
        let span = alwaysScroll && !needsScroll(textWidth: textWidth, available: available)
            ? max(textWidth, available)
            : textWidth
        let travel = max(1, span + gap)
        let distance = (max(0, elapsed) * speed).truncatingRemainder(dividingBy: travel)
        return -distance
    }
}
