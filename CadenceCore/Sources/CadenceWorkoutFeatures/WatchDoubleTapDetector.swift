import Foundation

/// Tells a quick second tap from two separate ones without a gesture
/// recognizer, so the first tap always acts immediately.
public struct WatchDoubleTapDetector: Equatable, Sendable {
    public static let interval: TimeInterval = 0.4
    private var lastTap: Date?

    public init() {}

    public mutating func isSecondTap(at now: Date) -> Bool {
        if let lastTap, now.timeIntervalSince(lastTap) <= Self.interval, now >= lastTap {
            self.lastTap = nil
            return true
        }
        lastTap = now
        return false
    }
}
