import CadenceCore
import Foundation

/// The heart rate section on every start page, as plain decisions.
public enum HeartRateStart {
    /// Running counts as vigorous (CDC: 6 METs or more); strength and other cardio as moderate.
    public static func defaultIntensity(for type: CardioType?) -> EstimatedCardioIntensity {
        type == .run ? .vigorous : .moderate
    }

    /// The source to show and use: the one used last, or what there is.
    public static func source(last: HeartRateAutoConnect.Source?, hasSavedStrap: Bool,
                              watchAvailable: Bool) -> HeartRateAutoConnect.Source {
        if let last { return last }
        return hasSavedStrap || !watchAvailable ? .bluetooth : .watch
    }

    /// Whether that source can give readings. Without it the workout is
    /// credited at the chosen intensity, exactly as with heart rate off.
    public static func isUsable(_ source: HeartRateAutoConnect.Source, hasStrap: Bool,
                                watchAvailable: Bool) -> Bool {
        source == .watch ? watchAvailable : hasStrap
    }

    /// The one-time tip belongs to a Watch someone just connected.
    public static func shouldShowAlwaysOnTip(watchRequested: Bool, hasSeenTip: Bool) -> Bool {
        watchRequested && !hasSeenTip
    }
}

/// What was picked on the start page that is open, until its workout starts.
public struct HeartRateStartChoice: Equatable, Sendable {
    public private(set) var page: UUID?
    public var intensity: EstimatedCardioIntensity?
    /// Connect was tapped for the Watch, so it already runs a workout.
    public var watchRequested = false
    public private(set) var isStarting = false

    public init() {}

    public mutating func open(page: UUID, type: CardioType?) {
        let requested = watchRequested
        self = HeartRateStartChoice()
        self.page = page
        watchRequested = requested
        intensity = HeartRateStart.defaultIntensity(for: type)
    }

    /// Start was tapped: the choice outlives the page until the workout takes it.
    public mutating func commit() { isStarting = true }

    /// The page went away. True when the Watch workout it started must stop.
    public mutating func close(page: UUID) -> Bool {
        guard self.page == page, !isStarting else { return false }
        defer { self = HeartRateStartChoice() }
        return watchRequested
    }

    /// Hands the intensity to the workout that starts now.
    public mutating func take(for type: CardioType?) -> EstimatedCardioIntensity {
        defer { self = HeartRateStartChoice() }
        return intensity ?? HeartRateStart.defaultIntensity(for: type)
    }
}
