import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation

/// Supported live cardio readings. Each sport has a fixed priority order; a
/// reading with no sensor/GPS data is shown as an em dash rather than a fake 0.
public enum CardioLiveMetricKind: String, Equatable, Sendable, Identifiable {
    case pace, elapsed, distance, pulse, speed, split
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .pace: return String(localized: "Pace", bundle: FeatureLocalization.bundle)
        case .elapsed: return String(localized: "Duration", bundle: FeatureLocalization.bundle)
        case .distance: return String(localized: "Distance", bundle: FeatureLocalization.bundle)
        case .pulse: return String(localized: "Pulse", bundle: FeatureLocalization.bundle)
        case .speed: return String(localized: "Speed", bundle: FeatureLocalization.bundle)
        case .split: return String(localized: "Split", bundle: FeatureLocalization.bundle)
        }
    }

    public var accessibilityIdentifier: String { "outdoor.\(rawValue)" }
}

public struct CardioLiveMetric: Equatable, Sendable, Identifiable {
    public let kind: CardioLiveMetricKind
    public let title: String
    public let value: String
    public var id: String { kind.id }
    public var accessibilityIdentifier: String { kind.accessibilityIdentifier }

    public init(kind: CardioLiveMetricKind, title: String, value: String) {
        self.kind = kind
        self.title = title
        self.value = value
    }
}

public enum CardioLiveMetricPresenter {
    public static let dash = "—"

    public static func orderedKinds(for type: CardioType,
                                    indoor: Bool) -> [CardioLiveMetricKind] {
        switch type {
        case .run:
            return [.pace, .elapsed, .distance, .pulse]
        case .walk, .swim:
            return [.distance, .elapsed, .pace, .pulse]
        case .cycle:
            return indoor
                ? [.pulse, .elapsed, .distance, .speed]
                : [.speed, .distance, .elapsed, .pulse]
        case .rowing:
            return [.split, .distance, .elapsed, .pulse]
        case .boxing, .hiit, .elliptical, .stairClimber, .dance, .other:
            return [.elapsed, .pulse, .distance]
        }
    }

    public static func metrics(type: CardioType,
                               indoor: Bool,
                               elapsed: TimeInterval,
                               distanceMeters: Double?,
                               paceSecPerKm: Double?,
                               speedMetersPerSecond: Double?,
                               heartRateBPM: Double?,
                               splitSecPer500m: Double?) -> [CardioLiveMetric] {
        orderedKinds(for: type, indoor: indoor).map { kind in
            CardioLiveMetric(kind: kind, title: kind.title,
                             value: value(for: kind, elapsed: elapsed,
                                          distanceMeters: distanceMeters,
                                          paceSecPerKm: paceSecPerKm,
                                          speedMetersPerSecond: speedMetersPerSecond,
                                          heartRateBPM: heartRateBPM,
                                          splitSecPer500m: splitSecPer500m))
        }
    }

    private static func value(for kind: CardioLiveMetricKind,
                              elapsed: TimeInterval,
                              distanceMeters: Double?,
                              paceSecPerKm: Double?,
                              speedMetersPerSecond: Double?,
                              heartRateBPM: Double?,
                              splitSecPer500m: Double?) -> String {
        switch kind {
        case .pace:
            guard let paceSecPerKm, paceSecPerKm > 0, paceSecPerKm.isFinite else { return dash }
            return CardioMath.formatPace(secPerKm: paceSecPerKm)
        case .elapsed:
            return Format.duration(max(0, elapsed))
        case .distance:
            guard let distanceMeters, distanceMeters >= 0 else { return dash }
            return Format.distance(distanceMeters)
        case .pulse:
            guard let heartRateBPM, heartRateBPM > 0 else { return dash }
            return "\(Int(heartRateBPM.rounded())) bpm"
        case .speed:
            guard let speedMetersPerSecond, speedMetersPerSecond >= 0 else { return dash }
            return DistanceFormat.speed(metersPerSecond: speedMetersPerSecond, unit: DistanceFormat.storedUnit())
        case .split:
            guard let splitSecPer500m, splitSecPer500m > 0, splitSecPer500m.isFinite else { return dash }
            let total = Int(splitSecPer500m.rounded())
            return String(format: "%d:%02d /500m", total / 60, total % 60)
        }
    }
}
