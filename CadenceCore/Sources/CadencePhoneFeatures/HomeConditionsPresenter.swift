import Foundation

/// What the date-and-weather row above Today's recommendation shows beside the
/// date. The row is always present; only the weather half changes.
public enum HomeConditionsContent: Equatable, Sendable {
    case weather(HomeCoachWeatherDisplay)
    /// Weather use is off in Settings; offers to turn it on.
    case enable
    /// Location access is off; offers to open Settings.
    case openSettings
    case checking
    /// No current reading; offers to try again.
    case retry
}

public enum HomeConditionsPresenter {
    public static func content(display: HomeCoachWeatherDisplay?,
                               status: HomeCoachWeatherStatus) -> HomeConditionsContent {
        if let display { return .weather(display) }
        switch status {
        case .hidden, .disabled: return .enable
        case .denied: return .openSettings
        case .checking: return .checking
        // A reading older than 30 minutes no longer counts as current.
        case .unavailable, .available: return .retry
        }
    }

    public static func weatherText(_ display: HomeCoachWeatherDisplay) -> String {
        guard let temperature = display.temperatureText else { return display.conditionText }
        return "\(temperature) · \(display.conditionText)"
    }
}
