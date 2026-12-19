import CadenceCore
import CadenceFeatures
import Foundation

/// The value shown in the Coach Says weather row. A missing temperature is
/// represented by `nil` and omitted from copy; it is never rendered as 0°.
public struct HomeCoachWeatherDisplay: Equatable, Sendable {
    public let conditionText: String
    public let temperatureText: String?
    public let symbolName: String
    public let isUnsafe: Bool
    public let hazardReason: String?

    public init(conditionText: String, temperatureText: String?,
                symbolName: String, isUnsafe: Bool, hazardReason: String?) {
        self.conditionText = conditionText
        self.temperatureText = temperatureText
        self.symbolName = symbolName
        self.isUnsafe = isUnsafe
        self.hazardReason = hazardReason
    }

    public var accessibilityText: String {
        if let temperatureText {
            return "\(conditionText), \(temperatureText)"
        }
        return conditionText
    }

    public var accessibilityLabel: String {
        String(localized: "Current conditions: \(accessibilityText)",
               bundle: FeatureLocalization.bundle)
    }
}

/// Shared eligibility rules for showing a local weather claim. Both the
/// observation timestamp and the fetch timestamp must be in [0, 30 min).
public enum HomeWeatherEligibility {
    public static let maximumAge: TimeInterval = 30 * 60

    public static func isValid(snapshot: WorkoutWeatherSnapshot?,
                               cachedAt: Date?,
                               now: Date,
                               preferenceEnabled: Bool,
                               authorized: Bool) -> Bool {
        guard preferenceEnabled, authorized,
              let snapshot, let cachedAt,
              snapshot.condition != .unknown,
              let observedAt = snapshot.updatedAt else { return false }
        let observationAge = now.timeIntervalSince(observedAt)
        let fetchAge = now.timeIntervalSince(cachedAt)
        return observationAge >= 0 && observationAge < maximumAge
            && fetchAge >= 0 && fetchAge < maximumAge
    }

    public static func display(snapshot: WorkoutWeatherSnapshot?,
                               cachedAt: Date?,
                               now: Date,
                               preferenceEnabled: Bool,
                               authorized: Bool,
                               unit: MeasurementUnitPreference) -> HomeCoachWeatherDisplay? {
        guard isValid(snapshot: snapshot, cachedAt: cachedAt, now: now,
                      preferenceEnabled: preferenceEnabled, authorized: authorized),
              let snapshot else { return nil }
        let condition = conditionText(for: snapshot.condition)
        let temperature = snapshot.temperatureCelsius.map {
            temperatureText(celsius: $0, unit: unit)
        }
        return HomeCoachWeatherDisplay(
            conditionText: condition,
            temperatureText: temperature,
            symbolName: symbol(for: snapshot.condition),
            isUnsafe: snapshot.isOutdoorUnsafe,
            hazardReason: snapshot.outdoorUnsafeReason)
    }

    public static func conditionText(for condition: WorkoutWeatherCondition) -> String {
        switch condition {
        case .clear: return String(localized: "Clear", bundle: FeatureLocalization.bundle)
        case .partlyCloudy: return String(localized: "Partly cloudy", bundle: FeatureLocalization.bundle)
        case .cloudy: return String(localized: "Cloudy", bundle: FeatureLocalization.bundle)
        case .fog: return String(localized: "Foggy", bundle: FeatureLocalization.bundle)
        case .drizzle: return String(localized: "Drizzle", bundle: FeatureLocalization.bundle)
        case .rain: return String(localized: "Rain", bundle: FeatureLocalization.bundle)
        case .heavyRain: return String(localized: "Heavy rain", bundle: FeatureLocalization.bundle)
        case .thunderstorms: return String(localized: "Thunderstorms", bundle: FeatureLocalization.bundle)
        case .snow: return String(localized: "Snow", bundle: FeatureLocalization.bundle)
        case .sleet: return String(localized: "Sleet", bundle: FeatureLocalization.bundle)
        case .windy: return String(localized: "Windy", bundle: FeatureLocalization.bundle)
        case .extreme: return String(localized: "Extreme weather", bundle: FeatureLocalization.bundle)
        case .unknown: return String(localized: "Weather unavailable", bundle: FeatureLocalization.bundle)
        }
    }

    public static func temperatureText(celsius: Double,
                                       unit: MeasurementUnitPreference) -> String {
        switch unit {
        case .kilograms:
            return "\(Int(celsius.rounded()))°C"
        case .pounds:
            return "\(Int((celsius * 9 / 5 + 32).rounded()))°F"
        }
    }

    public static func symbol(for condition: WorkoutWeatherCondition) -> String {
        switch condition {
        case .clear, .partlyCloudy: return "sun.max.fill"
        case .cloudy, .fog, .windy: return "cloud.fill"
        case .drizzle: return "cloud.drizzle.fill"
        case .rain, .heavyRain: return "cloud.rain.fill"
        case .thunderstorms: return "cloud.bolt.rain.fill"
        case .snow, .sleet: return "cloud.snow.fill"
        case .extreme: return "exclamationmark.triangle.fill"
        case .unknown: return "cloud"
        }
    }
}
