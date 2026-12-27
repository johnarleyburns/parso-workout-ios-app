import Foundation

/// What the person last asked for, shown and spoken at once. Apple Health
/// confirms a pause or resume later, sometimes by many seconds.
public struct WatchPauseIntent: Equatable, Sendable {
    public private(set) var wantsPause: Bool?

    public init() {}

    public func isPaused(sessionIsPaused: Bool) -> Bool { wantsPause ?? sessionIsPaused }

    public mutating func request(pause: Bool) { wantsPause = pause }

    /// Health reported a state. Returns the wish that still has to be carried
    /// out, when the person changed their mind before the report came.
    public mutating func confirmed(paused: Bool) -> Bool? {
        guard let wish = wantsPause else { return nil }
        guard wish == paused else { return wish }
        wantsPause = nil
        return nil
    }

    public mutating func clear() { wantsPause = nil }
}
