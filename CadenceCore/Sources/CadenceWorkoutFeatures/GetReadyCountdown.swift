import Foundation

/// The seconds before a workout begins. More time can be added again and again
/// while someone is still getting ready.
public struct GetReadyCountdown: Equatable, Sendable {
    public static let defaultSeconds = 10
    public static let extraSeconds = 30

    public private(set) var remaining: Int
    public var isPaused = false

    public init(seconds: Int) { remaining = max(0, seconds) }

    public var isOver: Bool { remaining <= 0 }

    /// One second passes. Returns whether it counted.
    @discardableResult
    public mutating func tick() -> Bool {
        guard !isPaused, remaining > 0 else { return false }
        remaining -= 1
        return true
    }

    public mutating func addTime() { remaining += Self.extraSeconds }
}
