import Foundation
#if canImport(os)
import os
#endif

/// Versioned provenance for cardio intensity and guideline calculations.
public enum CardioAlgorithmVersion: String, Codable, Sendable, Equatable {
    case legacy
    case hrrGuidelineV1
}

public enum HRMaximumSource: String, Codable, Sendable, Equatable, Hashable {
    case laboratoryMeasured
    case fieldTest
    case observed
    case userEntered
    case agePredicted
    case unavailable

    public var displayName: String {
        switch self {
        case .laboratoryMeasured: return {
            #if os(Linux)
            "Laboratory measured"
            #else
            String(localized: "Laboratory measured", bundle: .module)
            #endif
        }()
        case .fieldTest: return {
            #if os(Linux)
            "Field tested"
            #else
            String(localized: "Field tested", bundle: .module)
            #endif
        }()
        case .observed: return {
            #if os(Linux)
            "Observed"
            #else
            String(localized: "Observed", bundle: .module)
            #endif
        }()
        case .userEntered: return {
            #if os(Linux)
            "User entered"
            #else
            String(localized: "User entered", bundle: .module)
            #endif
        }()
        case .agePredicted: return {
            #if os(Linux)
            "Age-estimated"
            #else
            String(localized: "Age-estimated", bundle: .module)
            #endif
        }()
        case .unavailable: return {
            #if os(Linux)
            "Unavailable"
            #else
            String(localized: "Unavailable", bundle: .module)
            #endif
        }()
        }
    }
}

public enum RelativeIntensity: String, Codable, Sendable, Equatable, Hashable {
    case veryLight, light, moderate, vigorous, veryHard, nearMaximal, unknown

    public var displayName: String {
        switch self {
        case .veryLight: return {
            #if os(Linux)
            "Very light"
            #else
            String(localized: "Very light", bundle: .module)
            #endif
        }()
        case .light: return {
            #if os(Linux)
            "Light"
            #else
            String(localized: "Light", bundle: .module)
            #endif
        }()
        case .moderate: return {
            #if os(Linux)
            "Moderate"
            #else
            String(localized: "Moderate", bundle: .module)
            #endif
        }()
        case .vigorous: return {
            #if os(Linux)
            "Vigorous"
            #else
            String(localized: "Vigorous", bundle: .module)
            #endif
        }()
        case .veryHard: return {
            #if os(Linux)
            "Very hard"
            #else
            String(localized: "Very hard", bundle: .module)
            #endif
        }()
        case .nearMaximal: return {
            #if os(Linux)
            "Near maximal"
            #else
            String(localized: "Near maximal", bundle: .module)
            #endif
        }()
        case .unknown: return {
            #if os(Linux)
            "Unclassified"
            #else
            String(localized: "Unclassified", bundle: .module)
            #endif
        }()
        }
    }
}

public enum GuidelineIntensity: String, Codable, Sendable, Equatable, Hashable {
    case belowModerate, moderate, vigorous, unknown

    public var displayName: String {
        switch self {
        case .belowModerate: return {
            #if os(Linux)
            "Below moderate"
            #else
            String(localized: "Below moderate", bundle: .module)
            #endif
        }()
        case .moderate: return {
            #if os(Linux)
            "Moderate"
            #else
            String(localized: "Moderate", bundle: .module)
            #endif
        }()
        case .vigorous: return {
            #if os(Linux)
            "Vigorous"
            #else
            String(localized: "Vigorous", bundle: .module)
            #endif
        }()
        case .unknown: return {
            #if os(Linux)
            "Unclassified"
            #else
            String(localized: "Unclassified", bundle: .module)
            #endif
        }()
        }
    }

    public var creditMultiplier: Double {
        switch self {
        case .belowModerate, .unknown: return 0
        case .moderate: return 1
        case .vigorous: return 2
        }
    }
}

public enum IntensityConfidence: String, Codable, Sendable, Equatable, Hashable {
    case high, medium, estimated, unavailable

    public var displayName: String { rawValue.capitalized }
}

public enum IntensityMethod: String, Codable, Sendable, Equatable, Hashable {
    case heartRateReserve
    case percentMaximumHeartRate
    case activityMetadata
    case estimatedIntensity
    case unavailable

    public var displayName: String {
        switch self {
        case .heartRateReserve: return {
            #if os(Linux)
            "Heart-rate reserve"
            #else
            String(localized: "Heart-rate reserve", bundle: .module)
            #endif
        }()
        case .percentMaximumHeartRate: return "% maximum heart rate"
        case .activityMetadata: return {
            #if os(Linux)
            "Activity metadata"
            #else
            String(localized: "Activity metadata", bundle: .module)
            #endif
        }()
        case .estimatedIntensity: return {
            #if os(Linux)
            "Estimated intensity"
            #else
            String(localized: "Estimated intensity", bundle: .module)
            #endif
        }()
        case .unavailable: return {
            #if os(Linux)
            "Unavailable"
            #else
            String(localized: "Unavailable", bundle: .module)
            #endif
        }()
        }
    }
}

/// The user's pre-workout choice when no heart-rate source is available. The
/// whole recorded duration is credited at the chosen guideline intensity.
public enum EstimatedCardioIntensity: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case moderate
    case vigorous

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .moderate:
            return {
                #if os(Linux)
                "Moderate"
                #else
                String(localized: "Moderate", bundle: .module)
                #endif
            }()
        case .vigorous:
            return {
                #if os(Linux)
                "Vigorous"
                #else
                String(localized: "Vigorous", bundle: .module)
                #endif
            }()
        }
    }

    public func minuteSummary(duration: TimeInterval) -> CardioMinuteSummary {
        let minutes = max(0, Int((duration / 60).rounded()))
        return CardioMinuteSummary.estimated(
            duration: duration,
            moderateMinutes: self == .moderate ? minutes : 0,
            vigorousMinutes: self == .vigorous ? minutes : 0)
    }
}

public enum TrainingZone: Int, Codable, CaseIterable, Hashable, Sendable {
    case z1 = 1, z2, z3, z4, z5

    public var displayName: String { {
        #if os(Linux)
        "Zone \(rawValue)"
        #else
        String(localized: "Zone \(rawValue)", bundle: .module)
        #endif
    }() }
}

public enum TrainingZonePolicy: String, Codable, Sendable, Equatable, Hashable {
    case hrrFiveZone
    case thresholdBased
    case custom

    public var displayName: String {
        switch self {
        case .hrrFiveZone: return "5-zone HRR"
        case .thresholdBased: return {
            #if os(Linux)
            "Threshold-based"
            #else
            String(localized: "Threshold-based", bundle: .module)
            #endif
        }()
        case .custom: return {
            #if os(Linux)
            "Custom"
            #else
            String(localized: "Custom", bundle: .module)
            #endif
        }()
        }
    }
}

/// User/profile inputs used by the pure classifier. VO₂ max is contextual only
/// in V1 and is deliberately never used to manufacture HR thresholds.
public struct CardioIntensityProfile: Codable, Equatable, Sendable {
    public var restingHR: Double?
    public var maximumHR: Double?
    public var maximumHRSource: HRMaximumSource
    public var vo2Max: Double?
    public var vt1HR: Double?
    public var vt2HR: Double?
    public var updatedAt: Date?

    public init(restingHR: Double? = nil, maximumHR: Double? = nil,
                maximumHRSource: HRMaximumSource = .unavailable,
                vo2Max: Double? = nil, vt1HR: Double? = nil, vt2HR: Double? = nil,
                updatedAt: Date? = nil) {
        self.restingHR = restingHR
        self.maximumHR = maximumHR
        self.maximumHRSource = maximumHRSource
        self.vo2Max = vo2Max
        self.vt1HR = vt1HR
        self.vt2HR = vt2HR
        self.updatedAt = updatedAt
    }

    public static func ageEstimated(age: Int?, restingHR: Double? = nil,
                                    updatedAt: Date? = nil) -> CardioIntensityProfile {
        guard let age, age > 0 else {
            return CardioIntensityProfile(restingHR: restingHR,
                                          maximumHR: nil,
                                          maximumHRSource: .unavailable,
                                          updatedAt: updatedAt)
        }
        return CardioIntensityProfile(restingHR: restingHR,
                                      maximumHR: HeartRateMaximum.tanaka(age: age),
                                      maximumHRSource: .agePredicted,
                                      updatedAt: updatedAt)
    }

    /// Applies the stable source precedence used by every recording surface:
    /// laboratory result, field test, observed maximum, explicit user entry,
    /// then age estimate. Invalid values are ignored rather than persisted as
    /// authoritative thresholds.
    public static func resolved(restingHR: Double? = nil,
                                laboratoryMaximumHR: Double? = nil,
                                fieldMaximumHR: Double? = nil,
                                observedMaximumHR: Double? = nil,
                                userEnteredMaximumHR: Double? = nil,
                                age: Int? = nil, vo2Max: Double? = nil,
                                updatedAt: Date? = nil) -> CardioIntensityProfile {
        let candidates: [(Double?, HRMaximumSource)] = [
            (laboratoryMaximumHR, .laboratoryMeasured),
            (fieldMaximumHR, .fieldTest),
            (observedMaximumHR, .observed),
            (userEnteredMaximumHR, .userEntered)
        ]
        if let (maximum, source) = candidates.first(where: { candidate in
            guard let value = candidate.0 else { return false }
            return value.isFinite && value >= 100 && value <= 240
        }) {
            return CardioIntensityProfile(restingHR: restingHR, maximumHR: maximum,
                                          maximumHRSource: source, vo2Max: vo2Max,
                                          updatedAt: updatedAt)
        }
        var profile = ageEstimated(age: age, restingHR: restingHR, updatedAt: updatedAt)
        profile.vo2Max = vo2Max
        return profile
    }

    public var validHeartRateReserve: Double? {
        guard let restingHR, let maximumHR,
              restingHR > 0, maximumHR > restingHR else { return nil }
        return maximumHR - restingHR
    }

    /// The heart-rate threshold (BPM) below which cardio minutes are
    /// unattributed rather than credited to a guideline zone — the HRR
    /// formula when resting HR is known, else the %max-HR fallback,
    /// matching `CardioIntensityClassifier`'s own branching exactly. `nil`
    /// when no maximum HR is available at all.
    public var belowModerateThresholdBPM: Double? {
        if let restingHR, let hrr = validHeartRateReserve {
            return restingHR + CardioIntensityPolicy.veryLightHRR * hrr
        }
        guard let maximumHR, maximumHR > 0 else { return nil }
        return CardioIntensityPolicy.moderateMinimumMaximumFraction * maximumHR
    }
}

public enum HeartRateMaximum {
    /// Tanaka et al. (2001): HRmax = 208 − 0.7 × age. This is an estimate,
    /// never presented as a measured maximum.
    public static func tanaka(age: Int) -> Double {
        208 - 0.7 * Double(age)
    }
}

/// One timestamped heart-rate sample classified independently of workout type.
public struct IntensityClassification: Codable, Equatable, Sendable {
    public let heartRate: Double?
    public let hrrFraction: Double?
    public let maximumFraction: Double?
    public let relativeIntensity: RelativeIntensity
    public let guidelineIntensity: GuidelineIntensity
    public let trainingZone: TrainingZone?
    public let method: IntensityMethod
    public let confidence: IntensityConfidence

    public init(heartRate: Double?, hrrFraction: Double?, maximumFraction: Double?,
                relativeIntensity: RelativeIntensity, guidelineIntensity: GuidelineIntensity,
                trainingZone: TrainingZone?, method: IntensityMethod,
                confidence: IntensityConfidence) {
        self.heartRate = heartRate
        self.hrrFraction = hrrFraction
        self.maximumFraction = maximumFraction
        self.relativeIntensity = relativeIntensity
        self.guidelineIntensity = guidelineIntensity
        self.trainingZone = trainingZone
        self.method = method
        self.confidence = confidence
    }
}

/// All boundaries live here so the UI, iPhone, Watch, and weekly aggregation
/// cannot silently drift. HRR is treated as %VO₂ reserve, not %VO₂ max.
public enum CardioIntensityPolicy {
    public static let algorithmVersion: CardioAlgorithmVersion = .hrrGuidelineV1
    public static let trainingZonePolicy: TrainingZonePolicy = .hrrFiveZone
    public static let veryLightHRR = 0.30
    public static let lightHRR = 0.40
    public static let moderateHRR = 0.60
    public static let veryHardHRR = 0.85
    public static let nearMaximalHRR = 0.95
    /// When resting HR is unavailable, use the conventional 50–70% of maximum
    /// HR moderate band. This keeps the fallback aligned with the app's Z2
    /// display instead of treating all Z2 time as zero-credit.
    public static let moderateMinimumMaximumFraction = 0.50
    public static let moderateMaximumFraction = 0.70
    public static let vigorousMaximumFraction = 0.80
    public static let citationIDs = ["swainLeutholtz1997HRR", "acsmGarber2011AerobicGuidelines",
                                     "piercy2018PhysicalActivityGuidelines",
                                     "mezzani2013AerobicIntensity", "tanakaMaxHR2001"]
    /// Evidence that resistance training itself induces a cardiorespiratory response.
    public static let strengthCardioCitationIDs = ["squatCardiorespiratory2024", "resistanceCircuitBodyComp2021",
                                                   "resistanceCircuitVo2max2017", "metabolicResistanceTraining2025",
                                                   "circuitResistanceCardiac2022"]
}

public enum CardioIntensityClassifier {
    public static func classify(heartRate: Double, profile: CardioIntensityProfile,
                                zonePolicy: TrainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy)
        -> IntensityClassification {
        guard heartRate.isFinite, heartRate >= 30, heartRate <= 240 else {
            return unavailable(heartRate: heartRate)
        }

        if let hrr = profile.validHeartRateReserve, let maximumHR = profile.maximumHR {
            let fraction = (heartRate - profile.restingHR!) / hrr
            let relative: RelativeIntensity
            switch fraction {
            case ..<CardioIntensityPolicy.veryLightHRR: relative = .veryLight
            case ..<CardioIntensityPolicy.lightHRR: relative = .light
            case ..<CardioIntensityPolicy.moderateHRR: relative = .moderate
            case ..<CardioIntensityPolicy.veryHardHRR: relative = .vigorous
            case ..<CardioIntensityPolicy.nearMaximalHRR: relative = .veryHard
            default: relative = .nearMaximal
            }
            // Zone 2 (30–<40% HRR) counts as moderate, matching the percent-max
            // fallback; only Zone 1 is below moderate.
            let guideline: GuidelineIntensity = fraction < CardioIntensityPolicy.veryLightHRR
                ? .belowModerate : fraction < CardioIntensityPolicy.moderateHRR ? .moderate : .vigorous
            return IntensityClassification(
                heartRate: heartRate, hrrFraction: fraction,
                maximumFraction: heartRate / maximumHR, relativeIntensity: relative,
                guidelineIntensity: guideline, trainingZone: zone(forHRR: fraction, policy: zonePolicy),
                method: .heartRateReserve,
                confidence: confidence(for: profile.maximumHRSource))
        }

        guard let maximumHR = profile.maximumHR, maximumHR > 0 else {
            return unavailable(heartRate: heartRate)
        }
        let fraction = heartRate / maximumHR
        let relative: RelativeIntensity
        switch fraction {
        case ..<0.60: relative = .veryLight
        case ..<0.70: relative = .light
        case ..<0.80: relative = .moderate
        case ..<0.90: relative = .vigorous
        case ..<0.95: relative = .veryHard
        default: relative = .nearMaximal
        }
        let guideline: GuidelineIntensity = fraction < CardioIntensityPolicy.moderateMinimumMaximumFraction
            ? .belowModerate
            : fraction < CardioIntensityPolicy.moderateMaximumFraction ? .moderate : .vigorous
        return IntensityClassification(
            heartRate: heartRate, hrrFraction: nil, maximumFraction: fraction,
            relativeIntensity: relative, guidelineIntensity: guideline,
            trainingZone: zone(forMaximumFraction: fraction),
            method: .percentMaximumHeartRate,
            confidence: confidence(for: profile.maximumHRSource))
    }

    private static func zone(forHRR fraction: Double, policy: TrainingZonePolicy) -> TrainingZone? {
        guard policy == .hrrFiveZone else { return nil }
        switch fraction {
        case ..<CardioIntensityPolicy.veryLightHRR: return .z1
        case ..<CardioIntensityPolicy.lightHRR: return .z2
        case ..<CardioIntensityPolicy.moderateHRR: return .z3
        case ..<CardioIntensityPolicy.veryHardHRR: return .z4
        default: return .z5
        }
    }

    private static func zone(forMaximumFraction fraction: Double) -> TrainingZone {
        // z1's upper bound must match `moderateMinimumMaximumFraction` exactly
        // so "zone 1" never disagrees with the belowModerate guideline credit.
        switch fraction {
        case ..<CardioIntensityPolicy.moderateMinimumMaximumFraction: return .z1
        case ..<0.70: return .z2
        case ..<0.80: return .z3
        case ..<0.90: return .z4
        default: return .z5
        }
    }

    private static func unavailable(heartRate: Double?) -> IntensityClassification {
        IntensityClassification(heartRate: heartRate, hrrFraction: nil, maximumFraction: nil,
                                relativeIntensity: .unknown, guidelineIntensity: .unknown,
                                trainingZone: nil, method: .unavailable, confidence: .unavailable)
    }

    private static func confidence(for source: HRMaximumSource) -> IntensityConfidence {
        switch source {
        case .laboratoryMeasured, .fieldTest: return .high
        case .observed, .userEntered: return .medium
        case .agePredicted: return .estimated
        case .unavailable: return .unavailable
        }
    }
}

public struct CardioMinuteSummary: Codable, Equatable, Sendable {
    public let actualDuration: TimeInterval
    public let classifiedDuration: TimeInterval
    public let unclassifiedDuration: TimeInterval
    public let belowModerateDuration: TimeInterval
    public let moderateDuration: TimeInterval
    public let vigorousDuration: TimeInterval
    public let zoneDurations: [TrainingZone: TimeInterval]
    public let algorithmVersion: CardioAlgorithmVersion
    public let method: IntensityMethod
    public let confidence: IntensityConfidence

    public init(actualDuration: TimeInterval, classifiedDuration: TimeInterval,
                unclassifiedDuration: TimeInterval, belowModerateDuration: TimeInterval,
                moderateDuration: TimeInterval, vigorousDuration: TimeInterval,
                zoneDurations: [TrainingZone: TimeInterval],
                algorithmVersion: CardioAlgorithmVersion = CardioIntensityPolicy.algorithmVersion,
                method: IntensityMethod, confidence: IntensityConfidence) {
        self.actualDuration = actualDuration
        self.classifiedDuration = classifiedDuration
        self.unclassifiedDuration = unclassifiedDuration
        self.belowModerateDuration = belowModerateDuration
        self.moderateDuration = moderateDuration
        self.vigorousDuration = vigorousDuration
        self.zoneDurations = zoneDurations
        self.algorithmVersion = algorithmVersion
        self.method = method
        self.confidence = confidence
    }

    public var moderateEquivalentMinutes: Double {
        moderateDuration / 60 + 2 * vigorousDuration / 60
    }

    /// Returns a copy with user-entered moderate / vigorous whole minutes (e.g.
    /// when the heart-rate link failed). Zone detail is dropped because it no
    /// longer describes the edited minutes; the method is `activityMetadata`.
    public func withManualMinutes(moderate: Int, vigorous: Int) -> CardioMinuteSummary {
        let mod = TimeInterval(max(0, moderate) * 60)
        let vig = TimeInterval(max(0, vigorous) * 60)
        let actual = max(actualDuration, mod + vig)
        return CardioMinuteSummary(
            actualDuration: actual, classifiedDuration: mod + vig,
            unclassifiedDuration: max(0, actual - mod - vig), belowModerateDuration: 0,
            moderateDuration: mod, vigorousDuration: vig, zoneDurations: [:],
            algorithmVersion: algorithmVersion, method: .activityMetadata, confidence: .high)
    }

    /// Summary for a session that had no heart-rate classification at all.
    public static func manual(moderate: Int, vigorous: Int, sessionDuration: TimeInterval)
        -> CardioMinuteSummary {
        CardioMinuteSummary(
            actualDuration: sessionDuration, classifiedDuration: 0, unclassifiedDuration: sessionDuration,
            belowModerateDuration: 0, moderateDuration: 0, vigorousDuration: 0, zoneDurations: [:],
            method: .unavailable, confidence: .unavailable
        ).withManualMinutes(moderate: moderate, vigorous: vigorous)
    }

    /// A user estimate chosen before a no-HR workout. It is deliberately marked
    /// as estimated so the summary can say where the minutes came from.
    public static func estimated(duration: TimeInterval,
                                 moderateMinutes: Int,
                                 vigorousMinutes: Int) -> CardioMinuteSummary {
        let mod = TimeInterval(max(0, moderateMinutes) * 60)
        let vig = TimeInterval(max(0, vigorousMinutes) * 60)
        let actual = max(duration, mod + vig)
        return CardioMinuteSummary(
            actualDuration: actual, classifiedDuration: mod + vig,
            unclassifiedDuration: max(0, actual - mod - vig), belowModerateDuration: 0,
            moderateDuration: mod, vigorousDuration: vig, zoneDurations: [:],
            method: .estimatedIntensity, confidence: .estimated)
    }
}

public extension CardioWorkoutSummary {
    /// Apply a user's pre-workout intensity estimate only when no measured HR
    /// arrived. Measured samples always win over an estimate.
    mutating func applyEstimatedIntensity(_ estimate: EstimatedCardioIntensity?) {
        guard let estimate, hrSamples.isEmpty else { return }
        intensitySummary = estimate.minuteSummary(
            duration: max(0, end.timeIntervalSince(start)))
    }
}

/// Integrates valid HR samples by carrying each reading forward to the next
/// reading (and the final reading to workout end), our best estimate for a
/// sparse capture.
public enum CardioMinuteAccumulator {
    public static func summarize(duration: TimeInterval, samples: [HRSamplePoint],
                                 profile: CardioIntensityProfile,
                                 zonePolicy: TrainingZonePolicy = CardioIntensityPolicy.trainingZonePolicy)
        -> CardioMinuteSummary {
        let total = max(0, duration)
        let valid = samples.filter { $0.t.isFinite && $0.bpm.isFinite && $0.bpm >= 30 && $0.bpm <= 240 }
            .sorted { $0.t < $1.t }
        var buckets: [RelativeIntensity: TimeInterval] = [:]
        var guideline: [GuidelineIntensity: TimeInterval] = [:]
        var zones: [TrainingZone: TimeInterval] = [:]
        var classified = 0.0
        var unclassified = 0.0
        var cursor = 0.0
        var methods = Set<IntensityMethod>()
        var confidences = Set<IntensityConfidence>()

        for (index, sample) in valid.enumerated() {
            let start = min(total, max(0, sample.t))
            if start > cursor { unclassified += start - cursor }
            let next = index + 1 < valid.count ? min(total, max(start, valid[index + 1].t)) : total
            let representedEnd = next
            if representedEnd > start {
                let result = CardioIntensityClassifier.classify(heartRate: sample.bpm,
                                                                 profile: profile,
                                                                 zonePolicy: zonePolicy)
                let span = representedEnd - start
                if result.guidelineIntensity == .unknown {
                    unclassified += span
                } else {
                    classified += span
                    buckets[result.relativeIntensity, default: 0] += span
                    guideline[result.guidelineIntensity, default: 0] += span
                    if let zone = result.trainingZone { zones[zone, default: 0] += span }
                    methods.insert(result.method)
                    confidences.insert(result.confidence)
                }
                cursor = max(cursor, representedEnd)
            }
        }
        if valid.isEmpty { unclassified = total }
        else if cursor < total { unclassified += total - cursor }

        let method = methods.count == 1 ? methods.first! : methods.isEmpty ? .unavailable : .activityMetadata
        let confidence: IntensityConfidence
        if confidences.contains(.unavailable) || methods.isEmpty { confidence = .unavailable }
        else if confidences.contains(.estimated) { confidence = .estimated }
        else if confidences.contains(.medium) { confidence = .medium }
        else { confidence = .high }
        return CardioMinuteSummary(
            actualDuration: total,
            classifiedDuration: min(total, classified),
            unclassifiedDuration: min(total, unclassified),
            belowModerateDuration: guideline[.belowModerate, default: 0],
            moderateDuration: guideline[.moderate, default: 0],
            vigorousDuration: guideline[.vigorous, default: 0],
            zoneDurations: zones,
            method: method,
            confidence: confidence)
    }
}

public struct WeeklyCardioSummary: Codable, Equatable, Sendable {
    public let actualMinutes: Double
    public let belowModerateMinutes: Double
    public let moderateMinutes: Double
    public let vigorousMinutes: Double
    public let moderateEquivalentMinutes: Double
    public let unclassifiedMinutes: Double
    public let zoneMinutes: [TrainingZone: Double]
    public let guidelineTarget: Double
    public let personalActualMinutesTarget: Double?
    public let algorithmVersion: CardioAlgorithmVersion

    public init(actualMinutes: Double, belowModerateMinutes: Double,
                moderateMinutes: Double, vigorousMinutes: Double,
                moderateEquivalentMinutes: Double, unclassifiedMinutes: Double,
                zoneMinutes: [TrainingZone: Double], guidelineTarget: Double = 300,
                personalActualMinutesTarget: Double? = nil,
                algorithmVersion: CardioAlgorithmVersion) {
        self.actualMinutes = actualMinutes
        self.belowModerateMinutes = belowModerateMinutes
        self.moderateMinutes = moderateMinutes
        self.vigorousMinutes = vigorousMinutes
        self.moderateEquivalentMinutes = moderateEquivalentMinutes
        self.unclassifiedMinutes = unclassifiedMinutes
        self.zoneMinutes = zoneMinutes
        self.guidelineTarget = guidelineTarget
        self.personalActualMinutesTarget = personalActualMinutesTarget
        self.algorithmVersion = algorithmVersion
    }

    public static let empty = WeeklyCardioSummary(
        actualMinutes: 0, belowModerateMinutes: 0, moderateMinutes: 0,
        vigorousMinutes: 0, moderateEquivalentMinutes: 0, unclassifiedMinutes: 0,
        zoneMinutes: [:], algorithmVersion: CardioAlgorithmVersion.hrrGuidelineV1)
}

public enum WeeklyCardioAggregator {
    #if canImport(os)
    /// Test-only seam: counts `summarize` invocations made inside a
    /// `$invocationProbe.withValue(...)` scope. Nil (and free) in production.
    final class InvocationProbe: Sendable {
        private let storage = OSAllocatedUnfairLock(initialState: 0)
        var count: Int { storage.withLock { $0 } }
        func record() { storage.withLock { $0 += 1 } }
    }
    @TaskLocal static var invocationProbe: InvocationProbe?
    #endif

    public static func summarize(_ workouts: [CardioWorkout], since: Date,
                                 profile: CardioIntensityProfile? = nil,
                                 actualMinutesTarget: Double? = nil,
                                 sessions: [WorkoutSession] = []) -> WeeklyCardioSummary {
        #if canImport(os)
        invocationProbe?.record()
        #endif
        var actual = 0.0
        var below = 0.0
        var moderate = 0.0
        var vigorous = 0.0
        var unclassified = 0.0
        var zones: [TrainingZone: Double] = [:]
        var usedLegacy = false
        for workout in workouts where workout.deletedAt == nil && workout.start >= since {
            let duration = max(0, workout.duration)
            actual += duration / 60
            let summary: CardioMinuteSummary?
            // Recalculate whenever current HR/profile data is available. Older
            // rows may contain a summary produced before the Z2 fallback was
            // corrected, and keeping that stored value would make real moderate
            // work remain at zero credit forever.
            if let profile, !workout.orderedHRSamples.isEmpty {
                summary = CardioMinuteAccumulator.summarize(
                    duration: duration, samples: workout.orderedHRSamples.map { HRSamplePoint(t: $0.t, bpm: $0.bpm) },
                    profile: profile)
            } else if let stored = workout.intensitySummary {
                summary = stored
            } else {
                summary = nil
                usedLegacy = true
            }
            guard let summary else {
                unclassified += duration / 60
                continue
            }
            below += summary.belowModerateDuration / 60
            moderate += summary.moderateDuration / 60
            vigorous += summary.vigorousDuration / 60
            unclassified += summary.unclassifiedDuration / 60
            for (zone, seconds) in summary.zoneDurations { zones[zone, default: 0] += seconds / 60 }
        }
        // Strength sessions with heart-rate data also induce a cardiorespiratory
        // response; count them by the same HR guidelines. Sessions without HR data
        // contribute nothing (no invented credit).
        for session in sessions where session.deletedAt == nil && session.date >= since {
            let points = session.hrSamplePoints
            let summary: CardioMinuteSummary
            if session.isManualCardioMinutesOverride, let stored = session.intensitySummary {
                summary = stored
            } else if let profile, !points.isEmpty {
                summary = CardioMinuteAccumulator.summarize(
                    duration: max(session.duration, points.map(\.t).max() ?? 0),
                    samples: points, profile: profile)
            } else if let stored = session.intensitySummary {
                summary = stored
            } else {
                continue
            }
            actual += summary.actualDuration / 60
            below += summary.belowModerateDuration / 60
            moderate += summary.moderateDuration / 60
            vigorous += summary.vigorousDuration / 60
            unclassified += summary.unclassifiedDuration / 60
            for (zone, seconds) in summary.zoneDurations { zones[zone, default: 0] += seconds / 60 }
        }
        return WeeklyCardioSummary(
            actualMinutes: actual, belowModerateMinutes: below,
            moderateMinutes: moderate, vigorousMinutes: vigorous,
            moderateEquivalentMinutes: moderate + vigorous * 2,
            unclassifiedMinutes: unclassified, zoneMinutes: zones,
            guidelineTarget: 300, personalActualMinutesTarget: actualMinutesTarget,
            algorithmVersion: usedLegacy ? .legacy : .hrrGuidelineV1)
    }
}
