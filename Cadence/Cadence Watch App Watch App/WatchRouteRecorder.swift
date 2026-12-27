import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CoreLocation
import Foundation
import HealthKit

/// Records where an outdoor Watch workout went, when it was paused and which
/// laps were marked. The Watch needs no phone nearby for any of it.
@Observable
@MainActor
final class WatchRouteRecorder: NSObject {
    private(set) var track = RouteTrackBuilder()
    private(set) var laps: [CardioLap] = []
    /// The latest finished mile or kilometer, shown for a few seconds.
    private(set) var latestSplit: (text: String, at: Date)?
    private(set) var isRecording = false
    private(set) var sensorText: String?
    @ObservationIgnored private var cadence = SensorSeries()
    @ObservationIgnored private var power = SensorSeries()

    @ObservationIgnored private var startedAt = Date()
    @ObservationIgnored private var type: CardioType = .run
    @ObservationIgnored private var usesGPS = false
    @ObservationIgnored private var locations: [CLLocation] = []
    @ObservationIgnored private var splitCues: SplitCueTracker?
    @ObservationIgnored private var goalCues: GoalCueTracker?
    @ObservationIgnored private var goalIsTime = false
    @ObservationIgnored private var lastElevation: (change: ElevationChange, at: Date)?
    @ObservationIgnored private var lastJournal = Date.distantPast
    @ObservationIgnored private lazy var manager: CLLocationManager = {
        let m = CLLocationManager()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyBest
        m.activityType = .fitness
        return m
    }()

    private static let journal = CardioJournalStore(
        directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0])

    /// Asking for background updates without the mode in Info.plist ends the
    /// app, so the built bundle is asked first. A run then still works; its
    /// route is only as good as the running workout session keeps it.
    private static let mayRunInBackground =
        (Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?.contains("location") == true

    var distanceMeters: Double { track.distanceMeters }

    /// Climb and descent so far. It is worked out from the whole route, so on a
    /// long one only every ten seconds.
    func elevation(at now: Date = Date()) -> ElevationChange? {
        if let lastElevation, now.timeIntervalSince(lastElevation.at) < 10 { return lastElevation.change }
        lastElevation = track.elevation.map { ($0, now) }
        return lastElevation?.change
    }

    // MARK: Session

    func start(type: CardioType, usesGPS: Bool, at date: Date) {
        reset(type: type, usesGPS: usesGPS, at: date)
        beginLocations()
    }

    /// Continues after watchOS restarted the app during a workout.
    func recover(type: CardioType, usesGPS: Bool, startedAt: Date) {
        reset(type: type, usesGPS: usesGPS, at: startedAt)
        if let entry = Self.journal.load(), abs(entry.start.timeIntervalSince(startedAt)) < 5 {
            track = entry.track ?? track
            laps = entry.laps
            splitCues?.catchUp(distanceMeters: track.distanceMeters, movingSeconds: movingSeconds(at: Date()))
        }
        beginLocations()
    }

    private func reset(type: CardioType, usesGPS: Bool, at date: Date) {
        self.type = type
        self.usesGPS = usesGPS
        startedAt = date
        track = RouteTrackBuilder(type: type)
        (cadence, power, sensorText) = (SensorSeries(), SensorSeries(), nil)
        laps = []
        locations = []
        latestSplit = nil
        lastElevation = nil
        lastJournal = .distantPast
        goalCues = nil
        splitCues = [.run, .walk, .cycle].contains(type) ? SplitCueTracker(unit: DistanceFormat.storedUnit()) : nil
        isRecording = true
    }

    private func beginLocations() {
        guard usesGPS else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            // The wrist is down for most of a run.
            if Self.mayRunInBackground { manager.allowsBackgroundLocationUpdates = true }
            manager.startUpdatingLocation()
        default: break
        }
    }

    func pause(at date: Date = Date()) { if isRecording { track.pause(at: offset(date)) } }
    func resume(at date: Date = Date()) { if isRecording { track.resume(at: offset(date)) } }

    func markLap(distanceMeters: Double, at date: Date = Date()) {
        guard isRecording, let lap = lap(distanceMeters: distanceMeters, at: date) else { return }
        laps.append(lap)
        saveJournal(at: date)
    }

    /// Stops recording. Returns the points kept, for the Health route.
    func stop() -> [CLLocation] {
        if usesGPS {
            manager.stopUpdatingLocation()
            if Self.mayRunInBackground { manager.allowsBackgroundLocationUpdates = false }
        }
        isRecording = false
        let kept = locations
        locations = []
        let journal = Self.journal
        Task.detached(priority: .utility) { journal.clear() }
        return kept
    }

    // MARK: Results

    private func offset(_ date: Date) -> TimeInterval { date.timeIntervalSince(startedAt) }

    private func movingSeconds(at date: Date) -> TimeInterval {
        let t = max(0, offset(date))
        return t - CardioPauses.paused(track.finishedPauses(at: t), before: t)
    }

    private func lap(distanceMeters: Double, at date: Date) -> CardioLap? {
        let start = laps.last?.end ?? 0, end = offset(date)
        guard end - start >= 1 else { return nil }
        return CardioLap(start: start, end: end,
                         activeSeconds: max(0, movingSeconds(at: date) - laps.reduce(0) { $0 + $1.activeSeconds }),
                         distanceMeters: max(0, distanceMeters - laps.reduce(0) { $0 + $1.distanceMeters }))
    }

    /// Everything the phone needs besides the route itself.
    func detail(distanceMeters: Double, movingSeconds: TimeInterval, endedAt: Date) -> CardioActivityDetail {
        var detail = CardioActivityDetail()
        let duration = max(0, offset(endedAt))
        detail.pauses = CardioPauses.normalized(track.finishedPauses(at: duration), duration: duration)
        // Without a recorded pause the measured time is still the truth.
        if detail.pauses.isEmpty, duration - movingSeconds > 1 { detail.statedMovingSeconds = movingSeconds }
        if !laps.isEmpty {
            detail.laps = laps + [lap(distanceMeters: distanceMeters, at: endedAt)].compactMap { $0 }
        }
        (detail.cadence, detail.averageCadence) = (cadence.points, cadence.average)
        (detail.power, detail.averagePower) = (power.points, power.average)
        return detail
    }

    // MARK: Bike sensors

    func addSensors(cadence rpm: Double?, power watts: Double?, now: Date = Date()) {
        guard isRecording, rpm != nil || watts != nil else { return }
        let t = offset(now)
        if let rpm { cadence.add(rpm, at: t) }
        if let watts { power.add(watts, at: t) }
        sensorText = [cadence.average == nil ? nil : cadence.points.last.map { "\(Int((rpm ?? $0.value).rounded())) rpm" },
                      power.average == nil ? nil : power.points.last.map { "\(Int((watts ?? $0.value).rounded())) W" }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: Splits

    /// Reports each finished mile or kilometer once.
    func updateSplits(distanceMeters: Double, spoken: Bool, now: Date = Date()) {
        guard isRecording, !track.isPaused else { return }
        updateGoal(distanceMeters: distanceMeters, spoken: spoken, now: now)
        guard let cue = splitCues?.update(distanceMeters: distanceMeters, movingSeconds: movingSeconds(at: now)),
              ActivityPreferences.shared.splitCues else { return }
        latestSplit = (SplitCuePhrase.written(cue), now)
        WatchHaptics.split()
        WatchWorkoutVoiceCoach.shared.speak(.split(cue), enabled: spoken)
    }

    func setGoal(_ spec: WorkoutConfigurationSpec?) {
        goalCues = spec?.goalCues
        goalIsTime = spec?.plannedDistanceMeters == nil
    }

    /// Halfway to the time or distance goal, and reaching it.
    private func updateGoal(distanceMeters: Double, spoken: Bool, now: Date) {
        let moving = movingSeconds(at: now)
        guard let cue = goalCues?.update(distanceMeters: goalIsTime ? moving : distanceMeters) else { return }
        if cue == .reached { WatchHaptics.success() } else { WatchHaptics.split() }
        WatchWorkoutVoiceCoach.shared.speak(.goal(cue, movingSeconds: moving), enabled: spoken)
    }

    /// Text for the first seconds after a split, then nil.
    func splitText(now: Date = Date()) -> String? {
        guard let latestSplit, now.timeIntervalSince(latestSplit.at) < 10 else { return nil }
        return latestSplit.text
    }

    // MARK: Locations

    fileprivate func add(_ new: [CLLocation]) {
        guard isRecording else { return }
        for location in new {
            let kept = track.add(LocationFix(t: offset(location.timestamp), lat: location.coordinate.latitude,
                                             lon: location.coordinate.longitude,
                                             elevation: location.verticalAccuracy > 0 ? location.altitude : 0,
                                             horizontalAccuracy: location.horizontalAccuracy),
                                 speed: location.speed >= 0 ? location.speed : nil)
            if kept { locations.append(location) }
        }
        saveJournal(at: Date())
    }

    private func saveJournal(at now: Date) {
        guard now.timeIntervalSince(lastJournal) >= CardioJournalStore.interval else { return }
        lastJournal = now
        let entry = CardioJournalEntry(sessionID: UUID(), type: type, start: startedAt, savedAt: now, track: track,
                                       hrSamples: [], laps: laps, customTitle: nil, goalMeters: nil)
        let journal = Self.journal
        Task.detached(priority: .utility) { try? journal.save(entry) }
    }
}

extension WatchRouteRecorder: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            guard let self, self.isRecording else { return }
            if self.manager.authorizationStatus != .notDetermined { self.beginLocations() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor [weak self] in self?.add(locations) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Core Location keeps trying by itself; the workout goes on without a route.
    }
}

/// Watch route files on their way to the phone. Each stays until the phone says
/// it arrived, so a run without the phone nearby still gets its map later.
enum WatchRouteOutbox {
    private static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("cardio-routes", isDirectory: true)
    }

    static func save(_ file: WatchRouteFile) -> Bool {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? file.encoded() else { return false }
        return (try? data.write(to: url(file.workoutID.uuidString), options: .atomic)) != nil
    }

    static func pending() -> [(id: String, url: URL)] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls.map { ($0.deletingPathExtension().lastPathComponent, $0) }
    }

    static func remove(_ id: String) { try? FileManager.default.removeItem(at: url(id)) }

    private static func url(_ id: String) -> URL { directory.appendingPathComponent("\(id).plist") }
}
