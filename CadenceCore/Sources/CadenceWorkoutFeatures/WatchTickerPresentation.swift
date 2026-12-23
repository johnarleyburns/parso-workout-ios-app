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
