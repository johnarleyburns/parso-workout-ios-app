import Foundation

/// The seconds before a workout begins. More time can be added again and again
/// while someone is still getting ready. It follows the clock, not the ticks, so
/// it keeps running while another app is in front; only Pause stops it.
public struct GetReadyCountdown: Equatable, Sendable {
    public static let defaultSeconds = 10
    public static let extraSeconds = 30

    public private(set) var remaining: Int
    /// Nil while paused.
    private var endsAt: Date?

    public init(seconds: Int, now: Date = Date()) {
        remaining = max(0, seconds)
        endsAt = now.addingTimeInterval(TimeInterval(remaining))
    }

    public var isOver: Bool { remaining <= 0 }
    public var isPaused: Bool { endsAt == nil }

    /// Catches up with the clock. Returns whether the number changed.
    @discardableResult
    public mutating func tick(now: Date = Date()) -> Bool {
        guard let endsAt, remaining > 0 else { return false }
        let left = endsAt.secondsLeft(at: now)
        guard left < remaining else { return false }
        remaining = left
        return true
    }

    public mutating func togglePause(now: Date = Date()) {
        if isPaused {
            endsAt = now.addingTimeInterval(TimeInterval(remaining))
        } else {
            tick(now: now)
            endsAt = nil
        }
    }

    public mutating func addTime() {
        remaining += Self.extraSeconds
        endsAt = endsAt?.addingTimeInterval(TimeInterval(Self.extraSeconds))
    }
}

extension Date {
    /// Whole seconds until this moment, to the nearest: a tick that comes a few
    /// milliseconds early or late must not repeat or skip a number.
    func secondsLeft(at now: Date) -> Int { max(0, Int(timeIntervalSince(now).rounded())) }
}
