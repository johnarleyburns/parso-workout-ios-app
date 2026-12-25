import Foundation

/// Reconnects the heart rate source used last time, so it takes no tap.
public enum HeartRateAutoConnect {
    public enum Source: String, Equatable, Sendable { case watch, bluetooth }

    public static let key = "heartRate.lastSource"

    public static func last(_ defaults: UserDefaults = .standard) -> Source? {
        defaults.string(forKey: key).flatMap(Source.init(rawValue:))
    }

    /// Called when someone picks a source or starts a workout with one.
    public static func remember(_ source: Source, _ defaults: UserDefaults = .standard) {
        defaults.set(source.rawValue, forKey: key)
    }

    /// What to connect when the screen opens. Nothing when heart rate is already
    /// live or on its way, so opening the screen never disturbs it.
    public static func choice(last: Source?, hasSavedStrap: Bool, watchAvailable: Bool,
                              strapConnected: Bool, watchBusy: Bool) -> Source? {
        guard !strapConnected, !watchBusy else { return nil }
        switch last {
        case .watch where watchAvailable: return .watch
        case .watch, .bluetooth, nil: return hasSavedStrap ? .bluetooth : nil
        }
    }
}
