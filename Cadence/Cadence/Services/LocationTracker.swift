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
    /// Location is turned off for Cladiron, so no route can be drawn.
    private(set) var denied = false
    /// The person set off again while the workout was still paused.
    private(set) var movedWhilePaused = false
    @ObservationIgnored private var pausedMovement: PausedMovementDetector?
    @ObservationIgnored var onMovedWhilePaused: (() -> Void)?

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

    /// Finds the signal during Get Ready, so the first minute is not a guess.
    /// Nothing is recorded until `start`.
    func warmUp() {
        startDate = nil
        #if DEBUG
        if PhoneScreenshotSupport.isScreenshotCapture { return }
        #endif
        manager?.requestWhenInUseAuthorization()
        // iOS starts no GPS for an app in the background, so it has to be running
        // already if someone leaves during Get Ready.
        manager?.allowsBackgroundLocationUpdates = true
        manager?.startUpdatingLocation()
    }

    func start(type: CardioType) {
        builder = RouteTrackBuilder(type: type)
        startDate = Date()
        pausedMovement = nil
        movedWhilePaused = false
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
        pausedMovement = PausedMovementDetector()
    }

    func resume(at date: Date) {
        guard let startDate else { return }
        builder.resume(at: date.timeIntervalSince(startDate))
        pausedMovement = nil
        movedWhilePaused = false
    }
}

extension LocationTracker: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorized = manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways
        denied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let start = startDate else { return }
        for loc in locations {
            let fix = LocationFix(
                t: loc.timestamp.timeIntervalSince(start),
                lat: loc.coordinate.latitude, lon: loc.coordinate.longitude,
                elevation: loc.verticalAccuracy > 0 ? loc.altitude : 0, horizontalAccuracy: loc.horizontalAccuracy)
            builder.add(fix, speed: loc.speed >= 0 ? loc.speed : nil)
            if pausedMovement?.add(fix) == true {
                movedWhilePaused = true
                onMovedWhilePaused?()
            }
        }
        onUpdate?()
    }
}
