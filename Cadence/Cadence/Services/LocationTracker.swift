import Foundation
import Observation
import CadenceCore
import CoreLocation

/// Observable GPS tracker for iPhone-only outdoor cardio (FR-2.2). Raw updates
/// go through `RouteTrackBuilder`, which decides what counts as movement.
@Observable
final class LocationTracker: NSObject, LocationTracking, @unchecked Sendable {
    private var builder = RouteTrackBuilder()
    private(set) var authorized = false

    private var manager: CLLocationManager?
    private var startDate: Date?
    /// Called after new points arrive, also while the phone is locked.
    @ObservationIgnored var onUpdate: (() -> Void)?

    override init() {
        super.init()
        let m = CLLocationManager()
        m.desiredAccuracy = kCLLocationAccuracyBest
        m.activityType = .fitness
        // iOS would otherwise stop a run at a long traffic light and never restart it.
        m.pausesLocationUpdatesAutomatically = false
        m.allowsBackgroundLocationUpdates = false
        manager = m
        manager?.delegate = self
    }

    var fixes: [LocationFix] { builder.fixes }
    var distanceMeters: Double { builder.distanceMeters }
    var pauses: [CardioPause] { builder.pauses }
    var track: RouteTrackBuilder? { startDate == nil ? nil : builder }
    var currentPace: Double? {
        startDate.flatMap { builder.currentPace(at: Date().timeIntervalSince($0)) }
    }

    /// GPS accuracy tier (field-testing §05/§06, decision #19). Balanced by
    /// default to save battery (NFR-7); high for racing/precision.
    func setHighAccuracy(_ high: Bool) {
        manager?.desiredAccuracy = high ? kCLLocationAccuracyBest : kCLLocationAccuracyNearestTenMeters
    }

    func requestAuthorization() {
        #if DEBUG
        if PhoneScreenshotSupport.isScreenshotCapture { return }
        #endif
        manager?.requestWhenInUseAuthorization()
    }

    func start() { start(type: .run) }

    func start(type: CardioType) {
        builder = RouteTrackBuilder(type: type)
        startDate = Date()
        #if DEBUG
        // Catalogue captures are deterministic simulator frames; never raise
        // a system location alert over them.
        if PhoneScreenshotSupport.isScreenshotCapture { return }
        #endif
        // Keep recording the route during a call / pocket (field-testing §05).
        // The "location" background mode and both usage strings are in
        // Info.plist. When In Use alone stops at lock, so ask for Always only
        // when the user is actively starting an outdoor workout.
        if manager?.authorizationStatus == .authorizedWhenInUse {
            manager?.requestAlwaysAuthorization()
        }
        manager?.allowsBackgroundLocationUpdates = true
        manager?.showsBackgroundLocationIndicator = true
        manager?.startUpdatingLocation()
    }

    func stop() {
        manager?.allowsBackgroundLocationUpdates = false
        manager?.stopUpdatingLocation()
    }

    func pause(at date: Date) {
        guard let startDate else { return }
        builder.pause(at: date.timeIntervalSince(startDate))
    }

    func resume(at date: Date) {
        guard let startDate else { return }
        builder.resume(at: date.timeIntervalSince(startDate))
    }
}

extension LocationTracker: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorized = manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let start = startDate else { return }
        for loc in locations {
            builder.add(LocationFix(
                t: loc.timestamp.timeIntervalSince(start),
                lat: loc.coordinate.latitude, lon: loc.coordinate.longitude,
                elevation: loc.altitude, horizontalAccuracy: loc.horizontalAccuracy),
                speed: loc.speed >= 0 ? loc.speed : nil)
        }
        onUpdate?()
    }
}
