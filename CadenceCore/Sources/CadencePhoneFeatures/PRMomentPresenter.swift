import CadenceFeatures
import Foundation
import CadenceCore
import CadenceWorkoutFeatures

public struct PRMoment: Equatable, Sendable {
    public let headline: String
    public let context: String
    public let performerName: String?
    public init(headline: String, context: String, performerName: String? = nil) {
        self.headline = headline; self.context = context; self.performerName = performerName
    }
}

/// Complete payload for the in-session PR takeover. It keeps the new value,
/// previous best, improvement, and governing rule together for phone/watch UI.
public struct PRTakeover: Equatable, Sendable {
    public let headline: String
    public let exerciseName: String
    public let newValue: String
    public let previousValue: String?
    public let improvement: String?
    public let ruleLabel: String

    public init(headline: String, exerciseName: String, newValue: String,
                previousValue: String?, improvement: String?, ruleLabel: String) {
        self.headline = headline; self.exerciseName = exerciseName
        self.newValue = newValue; self.previousValue = previousValue
        self.improvement = improvement; self.ruleLabel = ruleLabel
    }
}

public enum PRMomentPresenter {
    public static func takeover(for event: PREvent, unit: MeasurementUnitPreference,
                                performerName: String? = nil) -> PRTakeover {
        let headline: String
        if let performerName {
            #if os(Linux)
            headline = "\(performerName)'s new personal record"
            #else
            headline = String(localized: "\(performerName)'s new personal record",
                              bundle: FeatureLocalization.bundle)
            #endif
        } else {
            #if os(Linux)
            headline = "New personal record"
            #else
            headline = String(localized: "New personal record", bundle: FeatureLocalization.bundle)
            #endif
        }
        let previous = event.previous.map { valueLabel($0, kind: event.kind, unit: unit) }
        let improvement = event.previous.map {
            deltaLabel(event.value - $0, kind: event.kind, unit: unit)
        }
        let ruleLabel: String
        switch event.kind {
        case .weight: ruleLabel = {
            #if os(Linux)
            "Heaviest weight"
            #else
            String(localized: "Heaviest weight", bundle: FeatureLocalization.bundle)
            #endif
        }()
        case .e1RM: ruleLabel = {
            #if os(Linux)
            "Estimated one-rep max"
            #else
            String(localized: "Estimated one-rep max", bundle: FeatureLocalization.bundle)
            #endif
        }()
        case .volume: ruleLabel = {
            #if os(Linux)
            "Single-set volume"
            #else
            String(localized: "Single-set volume", bundle: FeatureLocalization.bundle)
            #endif
        }()
        }
        return PRTakeover(headline: headline, exerciseName: event.exerciseName.localizedExerciseName,
                          newValue: valueLabel(event.value, kind: event.kind, unit: unit),
                          previousValue: previous, improvement: improvement,
                          ruleLabel: ruleLabel)
    }

    public static func moment(exercise: String, loadText: String, changeText: String,
                              isNewPR: Bool, isWarmup: Bool, isPartnerSet: Bool,
                              performerName: String? = nil) -> PRMoment? {
        guard isNewPR, !isWarmup else { return nil }
        let headline: String
        if isPartnerSet {
            let partner: String
            #if os(Linux)
            partner = performerName ?? "Partner"
            #else
            partner = performerName ?? String(localized: "Partner", bundle: FeatureLocalization.bundle)
            #endif
            #if os(Linux)
            headline = "\(partner)'s new personal record"
            #else
            headline = String(localized: "\(partner)'s new personal record",
                              bundle: FeatureLocalization.bundle)
            #endif
        } else {
            #if os(Linux)
            headline = "New personal record"
            #else
            headline = String(localized: "New personal record", bundle: FeatureLocalization.bundle)
            #endif
        }
        return PRMoment(headline: headline,
                        context: "\(exercise.localizedExerciseName) \(loadText) · \(changeText)",
                        performerName: performerName)
    }

    private static func valueLabel(_ value: Double, kind: PRKind,
                                   unit: MeasurementUnitPreference) -> String {
        switch kind {
        case .weight: return Format.weight(value, unit: unit, decimals: 0)
        case .e1RM: return "\(Format.weight(value, unit: unit, decimals: 0)) e1RM"
        case .volume:
            let reps = Int(WorkoutMath.display(value, in: unit).rounded())
            #if os(Linux)
            return "\(reps) \(unit.abbreviation)·reps"
            #else
            return String(localized: "\(reps) \(unit.abbreviation)·reps",
                          bundle: FeatureLocalization.bundle)
            #endif
        }
    }

    private static func deltaLabel(_ value: Double, kind: PRKind,
                                   unit: MeasurementUnitPreference) -> String {
        switch kind {
        case .weight, .e1RM:
            let text = Format.weight(value, unit: unit, decimals: 0)
            #if os(Linux)
            return "+\(text) over previous"
            #else
            return String(localized: "+\(text) over previous", bundle: FeatureLocalization.bundle)
            #endif
        case .volume:
            let reps = Int(WorkoutMath.display(value, in: unit).rounded())
            #if os(Linux)
            return "+\(reps) \(unit.abbreviation)·reps over previous"
            #else
            return String(localized: "+\(reps) \(unit.abbreviation)·reps over previous",
                          bundle: FeatureLocalization.bundle)
            #endif
        }
    }
}
