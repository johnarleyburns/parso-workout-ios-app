import CadencePhoneFeatures
import CoreLocation
import Foundation
import WeatherKit

/// Maps WeatherKit values into the Foundation-only values used by the
/// recommendation engine. Kept internal so tests and diagnostics can inspect
/// the mapping without touching CoreLocation.
enum HomeWeatherKitMapping {
    static func condition(_ condition: WeatherCondition) -> WorkoutWeatherCondition {
        switch condition {
        case .clear, .mostlyClear:
            return .clear
        case .partlyCloudy:
            return .partlyCloudy
        case .mostlyCloudy, .cloudy:
            return .cloudy
        case .foggy, .haze, .smoky, .blowingDust:
            return .fog
        case .drizzle, .freezingDrizzle:
            return .drizzle
        case .rain, .sunShowers:
            return .rain
        case .heavyRain, .freezingRain:
            return .heavyRain
        case .snow, .heavySnow, .flurries, .sunFlurries, .blowingSnow:
            return .snow
        case .sleet, .wintryMix, .hail, .blizzard:
            return .sleet
        case .thunderstorms, .scatteredThunderstorms, .isolatedThunderstorms,
             .strongStorms, .tropicalStorm, .hurricane:
            return .thunderstorms
        case .breezy, .windy:
            return .windy
        case .frigid, .hot:
            return .extreme
        @unknown default:
            return .unknown
        }
    }

    static func snapshot(from weather: Weather) -> WorkoutWeatherSnapshot {
        let current = weather.currentWeather
        let hourly = weather.hourlyForecast.forecast.first
        return WorkoutWeatherSnapshot(
            condition: condition(current.condition),
            temperatureCelsius: current.temperature.converted(to: .celsius).value,
            feelsLikeCelsius: current.apparentTemperature.converted(to: .celsius).value,
            precipitationChance: hourly?.precipitationChance,
            windSpeedKph: current.wind.speed.converted(to: .kilometersPerHour).value,
            updatedAt: current.date)
    }
}

/// One-shot local weather for Home recommendations. Location is requested only
/// while the app is in use and only to obtain local weather; no route is
/// recorded or persisted here. Results are cached briefly to avoid repeated
/// location/WeatherKit calls while Home refreshes.
final class HomeWeatherProvider: NSObject, WorkoutWeatherProviding,
                               CLLocationManagerDelegate, @unchecked Sendable {
    static let shared = HomeWeatherProvider()

    private let manager = CLLocationManager()
    private let lock = NSLock()
    private var authorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
    private var cachedSnapshot: WorkoutWeatherSnapshot?
    private var cachedAt: Date?
    private let cacheLifetime: TimeInterval = 30 * 60

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.activityType = .other
    }

    func currentWeather() async -> WorkoutWeatherSnapshot? {
        #if DEBUG
        // Do not raise a location permission alert during screenshot catalogue
        // launches; Home renders deterministically without local weather.
        if PhoneScreenshotSupport.isScreenshotCapture { return nil }
        #endif
        if let cached = cachedWeather() { return cached }
        let status = await authorizationStatus()
        guard status == .authorizedWhenInUse || status == .authorizedAlways else {
            return nil
        }
        guard let location = await currentLocation() else { return nil }
        do {
            let weather = try await WeatherService.shared.weather(for: location)
            let snapshot = HomeWeatherKitMapping.snapshot(from: weather)
            store(snapshot)
            return snapshot
        } catch {
            return nil
        }
    }

    private func authorizationStatus() async -> CLAuthorizationStatus {
        let status = manager.authorizationStatus
        guard status == .notDetermined else { return status }
        return await withCheckedContinuation { continuation in
            lock.lock()
            authorizationContinuation = continuation
            lock.unlock()
            manager.requestWhenInUseAuthorization()
        }
    }

    private func currentLocation() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            lock.lock()
            locationContinuation = continuation
            lock.unlock()
            manager.requestLocation()
        }
    }

    private func cachedWeather() -> WorkoutWeatherSnapshot? {
        lock.lock()
        defer { lock.unlock() }
        guard let cachedSnapshot, let cachedAt,
              Date().timeIntervalSince(cachedAt) < cacheLifetime else { return nil }
        return cachedSnapshot
    }

    private func store(_ snapshot: WorkoutWeatherSnapshot) {
        lock.lock()
        cachedSnapshot = snapshot
        cachedAt = Date()
        lock.unlock()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        guard status != .notDetermined else { return }
        lock.lock()
        let continuation = authorizationContinuation
        authorizationContinuation = nil
        lock.unlock()
        continuation?.resume(returning: status)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let location = locations.last
        lock.lock()
        let continuation = locationContinuation
        locationContinuation = nil
        lock.unlock()
        continuation?.resume(returning: location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        lock.lock()
        let continuation = locationContinuation
        locationContinuation = nil
        lock.unlock()
        continuation?.resume(returning: nil)
    }
}
