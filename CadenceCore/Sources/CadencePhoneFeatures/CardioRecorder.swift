import CadenceFeatures
import Foundation
import Observation
import CadenceCore

/// Drives a live iPhone-recorded cardio workout (FR-2.2–2.4): elapsed time,
/// GPS distance/pace, live HR + zone, and a calorie estimate. Pulls from the
/// injected `LocationTracking` and `HeartRateMonitoring` services (real or fake).
///
/// Moved into CadenceFeatures (test-pyramid Phase 2). It now depends on the
/// CadenceCore service *protocols* rather than the app's concrete adapters, so it
/// is exercisable headlessly with fakes.
@Observable
public final class CardioRecorder {
    private let location: LocationTracking
    private let hrm: HeartRateMonitoring
    public let maxHR: Double

    public private(set) var type: CardioType = .run
    /// GPS is a per-session choice: a distance-capable activity can be
    /// recorded indoors without starting location services.
    public private(set) var usesGPS = false
    public private(set) var isRecording = false
    public private(set) var isPaused = false
    public private(set) var elapsed: Int = 0
    public private(set) var startDate = Date()
    public private(set) var hrSamples: [HRSamplePoint] = []
    public private(set) var laps: [CardioLap] = []
    /// Pauses of a workout without GPS; the location service keeps its own.
    private var indoorPauses: [CardioPause] = []
    private var pausedAt: Date?
    /// Asks the bike sensors for their latest reading each second.
    @ObservationIgnored public var bikeSensors: (() -> BikeSensorDecoder.Reading?)?
    @ObservationIgnored public var onEnd: (() -> Void)?
    public private(set) var latestSensors: BikeSensorDecoder.Reading?
    private var cadenceSeries = SensorSeries()
    private var powerSeries = SensorSeries()

    public init(location: LocationTracking, hrm: HeartRateMonitoring, maxHR: Double = 190) {
        self.location = location
        self.hrm = hrm
        self.maxHR = maxHR
    }

    // MARK: Control

    public func start(type: CardioType, usesGPS: Bool? = nil) {
        self.type = type
        self.usesGPS = usesGPS ?? type.usesGPS
        elapsed = 0
        hrSamples = []
        laps = []
        indoorPauses = []
        pausedAt = nil
        startDate = Date()
        isRecording = true
        isPaused = false
        (cadenceSeries, powerSeries, latestSensors) = (SensorSeries(), SensorSeries(), nil)
        if self.usesGPS { location.start(type: type) }
    }

    /// Climb and descent so far; nil without GPS.
    public var elevation: ElevationChange? { usesGPS ? location.track?.elevation : nil }

    public func tick() {
        guard isRecording, !isPaused else { return }
        elapsed += 1
        let sensors = bikeSensors?()
        if latestSensors != sensors { latestSensors = sensors }
        if let sensors {
            let offset = Date().timeIntervalSince(startDate)
            if let cadence = sensors.cadence { cadenceSeries.add(cadence, at: offset) }
            if let power = sensors.power { powerSeries.add(power, at: offset) }
        }
        if let bpm = hrm.currentBPM, bpm > 0 {
            // Ticks stop while the screen is locked, so a count of them falls behind.
            let offset = max(TimeInterval(elapsed), Date().timeIntervalSince(startDate))
            hrSamples.append(HRSamplePoint(t: offset, bpm: bpm))
        }
    }

    /// `date` is when movement stopped, which for an automatic pause is earlier.
    public func pause(at date: Date = Date()) {
        guard !isPaused else { return }
        isPaused = true
        pausedAt = date
        if usesGPS { location.pause(at: date) }
    }

    public func resume(at date: Date = Date()) {
        guard isPaused else { return }
        isPaused = false
        if let pausedAt, date > pausedAt { indoorPauses.append(pause(from: pausedAt, to: date)) }
        pausedAt = nil
        if usesGPS { location.resume(at: date) }
    }

    private func pause(from: Date, to: Date) -> CardioPause {
        CardioPause(start: max(0, from.timeIntervalSince(startDate)), end: to.timeIntervalSince(startDate))
    }

    /// Every pause so far; an open one ends at `date`.
    public func pauses(at date: Date = Date()) -> [CardioPause] {
        var all = indoorPauses
        if let pausedAt, date > pausedAt { all.append(pause(from: pausedAt, to: date)) }
        return CardioPauses.normalized(all, duration: max(0, date.timeIntervalSince(startDate)))
    }

    public func movingSeconds(at date: Date = Date()) -> TimeInterval {
        let elapsed = max(0, date.timeIntervalSince(startDate))
        return elapsed - CardioPauses.paused(pauses(at: date), before: elapsed)
    }

    /// Closes the current lap and starts the next one.
    @discardableResult
    public func markLap(at date: Date = Date()) -> CardioLap? {
        guard isRecording, !isPaused else { return nil }
        guard let lap = lap(endingAt: date) else { return nil }
        laps.append(lap)
        return lap
    }

    private func lap(endingAt date: Date) -> CardioLap? {
        let end = date.timeIntervalSince(startDate), start = laps.last?.end ?? 0
        guard end - start >= 1 else { return nil }
        let active = movingSeconds(at: date) - laps.reduce(0) { $0 + $1.activeSeconds }
        let meters = distanceMeters - laps.reduce(0) { $0 + $1.distanceMeters }
        return CardioLap(start: start, end: end, activeSeconds: max(0, active), distanceMeters: max(0, meters))
    }

    /// What a crash would otherwise lose.
    public func journalEntry(sessionID: UUID, customTitle: String?, goalMeters: Double?,
                             at date: Date = Date()) -> CardioJournalEntry {
        CardioJournalEntry(sessionID: sessionID, type: type, start: startDate, savedAt: date,
                           track: usesGPS ? location.track : nil, hrSamples: hrSamples, laps: laps,
                           customTitle: customTitle, goalMeters: goalMeters)
    }

    public func connectStrap() {
        hrm.startScanning()
        if let first = hrm.discovered.first { hrm.connect(first.id) }
    }

    /// Ends recording and returns a summary ready to persist (FR-2.5).
    public func end(at endedAt: Date = Date()) -> CardioWorkoutSummary {
        isRecording = false
        onEnd?()
        var detail = CardioActivityDetail()
        detail.pauses = pauses(at: endedAt)
        // The stretch after the last lap is a lap too; without laps there is none.
        detail.laps = laps + (laps.isEmpty ? [] : [lap(endingAt: endedAt)].compactMap { $0 })
        (detail.cadence, detail.averageCadence) = (cadenceSeries.points, cadenceSeries.average)
        (detail.power, detail.averagePower) = (powerSeries.points, powerSeries.average)
        if usesGPS { location.stop() }
        let summary = CardioWorkoutSummary(
            id: UUID(), type: type, start: startDate, end: endedAt,
            distanceMeters: usesGPS ? location.distanceMeters : nil,
            activeEnergyKcal: calories,
            hrSamples: hrSamples,
            route: usesGPS ? location.fixes : [], detail: detail)
        return summary
    }

    // MARK: Derived metrics

    public var currentBPM: Double? { hrm.currentBPM }
    public var distanceMeters: Double { usesGPS ? location.distanceMeters : 0 }
    /// Average over the whole workout.
    public var pace: Double? { CardioMath.paceSecPerKm(distanceMeters: distanceMeters, seconds: movingSeconds()) }
    /// Seconds per kilometer over the last half minute.
    public var currentPace: Double? { usesGPS && !isPaused ? location.currentPace : nil }
    public var avgHR: Double? {
        let v = hrSamples.map(\.bpm).filter { $0 > 0 }
        return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
    }
    public var zone: Int { CardioMath.hrZone(bpm: currentBPM ?? 0, maxHR: maxHR) }
    public var calories: Double {
        CardioMath.estimateCalories(type: type, seconds: TimeInterval(elapsed), avgHR: avgHR)
    }
    public var strapConnected: Bool {
        if case .connected = hrm.state { return true }
        return false
    }
}
