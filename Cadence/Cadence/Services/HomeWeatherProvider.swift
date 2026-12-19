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

/// One-shot local weather for Home recommendations. Passive reads never prompt
/// for location; only the explicit opt-in path calls `requestAuthorizationIfNeeded`.
/// Requests are shared across consumers, time out after eight seconds, and are
/// invalidated when the preference is disabled or authorization is revoked.
final class HomeWeatherProvider: NSObject, WorkoutWeatherProviding,
                               CLLocationManagerDelegate, @unchecked Sendable {
    static let shared = HomeWeatherProvider()

    private let manager = CLLocationManager()
    private let lock = NSLock()
    private var authorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
    private var locationRequestID = 0
    private var cachedSnapshot: WorkoutWeatherSnapshot?
    private var cachedAt: Date?
    private var inFlight: Task<WorkoutWeatherSnapshot?, Never>?
    private var generation = 0
    private let cacheLifetime: TimeInterval = 30 * 60
    private let timeoutSeconds: TimeInterval = 8

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.activityType = .other
    }

    /// Passive protocol entry point. Honors the stored explicit preference and
    /// never asks for permission.
    func currentWeather() async -> WorkoutWeatherSnapshot? {
        let enabled = UserDefaults.standard.bool(forKey: "settings.useWeatherForCoach")
        return await currentWeather(preferenceEnabled: enabled, now: Date())
    }

    /// Reads local weather only when the explicit preference is on and
    /// authorization is already granted. One in-flight request is shared.
    func currentWeather(preferenceEnabled: Bool, now: Date = Date()) async -> WorkoutWeatherSnapshot? {
        #if DEBUG
        if PhoneScreenshotSupport.isScreenshotCapture { return nil }
        #endif
        guard preferenceEnabled else {
            cancelOutstandingAndClearCache()
            return nil
        }
        guard Self.isAuthorized(manager.authorizationStatus) else {
            cancelOutstandingAndClearCache()
            return nil
        }
        let cached: WorkoutWeatherSnapshot? = lock.withLock {
            guard let cachedSnapshot, let cachedAt,
                  now.timeIntervalSince(cachedAt) >= 0,
                  now.timeIntervalSince(cachedAt) < cacheLifetime,
                  let observedAt = cachedSnapshot.updatedAt,
                  now.timeIntervalSince(observedAt) >= 0,
                  now.timeIntervalSince(observedAt) < HomeWeatherEligibility.maximumAge else { return nil }
            return cachedSnapshot
        }
        if let cached { return cached }
        let existing: Task<WorkoutWeatherSnapshot?, Never>? = lock.withLock { inFlight }
        if let existing { return await existing.value }
        let (token, task): (Int, Task<WorkoutWeatherSnapshot?, Never>) = lock.withLock {
            generation += 1
            let token = generation
            let created = Task<WorkoutWeatherSnapshot?, Never> { [weak self] in
                await self?.fetchWithTimeout(generation: token)
            }
            inFlight = created
            return (token, created)
        }
        let result = await task.value
        let stillValid: Bool = lock.withLock {
            if generation == token { inFlight = nil }
            return generation == token && preferenceEnabled
                && Self.isAuthorized(manager.authorizationStatus)
        }
        return stillValid ? result : nil
    }

    /// Called only from the explicit settings opt-in. Prompts when-in-use once.
    func requestAuthorizationIfNeeded() async -> CLAuthorizationStatus {
        let current = manager.authorizationStatus
        guard current == .notDetermined else { return current }
        return await withCheckedContinuation { continuation in
            lock.lock()
            if let existing = authorizationContinuation {
                lock.unlock()
                existing.resume(returning: manager.authorizationStatus)
                continuation.resume(returning: manager.authorizationStatus)
                return
            }
            authorizationContinuation = continuation
            lock.unlock()
            manager.requestWhenInUseAuthorization()
        }
    }

    func currentAuthorizationStatus() -> CLAuthorizationStatus {
        manager.authorizationStatus
    }

    func isWeatherAuthorized() -> Bool {
        Self.isAuthorized(manager.authorizationStatus)
    }

    static func isAuthorized(_ status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }

    /// Disable/revocation path: cancel work, clear the cache and reject late
    /// results by advancing the generation token.
    func cancelOutstandingAndClearCache() {
        lock.lock()
        generation += 1
        let task = inFlight
        inFlight = nil
        cachedSnapshot = nil
        cachedAt = nil
        lock.unlock()
        task?.cancel()
    }

    func clearCache() {
        cancelOutstandingAndClearCache()
    }

    private func fetchWithTimeout(generation token: Int) async -> WorkoutWeatherSnapshot? {
        guard let location = await oneShotLocation() else { return nil }
        let timeout = timeoutSeconds
        return await withTaskGroup(of: WorkoutWeatherSnapshot?.self) { group in
            group.addTask {
                do {
                    let weather = try await WeatherService.shared.weather(for: location)
                    let snapshot = HomeWeatherKitMapping.snapshot(from: weather)
                    guard !Task.isCancelled else { return nil }
                    self.store(snapshot, generation: token)
                    return snapshot
                } catch {
                    return nil
                }
            }
            group.addTask {
                try? await Task.sleep(for: .milliseconds(Int(timeout * 1000)))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private func oneShotLocation() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            lock.lock()
            if locationContinuation != nil {
                lock.unlock()
                continuation.resume(returning: nil)
                return
            }
            locationRequestID += 1
            let requestID = locationRequestID
            locationContinuation = continuation
            let timeout = timeoutSeconds
            lock.unlock()
            manager.requestLocation()
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [weak self] in
                guard let self else { return }
                self.lock.lock()
                let timedOut = self.locationRequestID == requestID ? self.locationContinuation : nil
                if self.locationRequestID == requestID {
                    self.locationContinuation = nil
                }
                self.lock.unlock()
                timedOut?.resume(returning: nil)
            }
        }
    }

    private func store(_ snapshot: WorkoutWeatherSnapshot, generation token: Int) {
        lock.lock()
        defer { lock.unlock() }
        guard generation == token, Self.isAuthorized(manager.authorizationStatus) else { return }
        cachedSnapshot = snapshot
        cachedAt = Date()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if !Self.isAuthorized(status) && status != .notDetermined {
            cancelOutstandingAndClearCache()
        }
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
        locationRequestID += 1
        lock.unlock()
        continuation?.resume(returning: location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        lock.lock()
        let continuation = locationContinuation
        locationContinuation = nil
        locationRequestID += 1
        lock.unlock()
        continuation?.resume(returning: nil)
    }
}
