import CadenceFeatures
import CadenceCore
import Foundation

/// Pure decisions behind the Watch field-testing batch. Keeping these out of
/// the SwiftUI views makes the requested behavior headlessly testable.
public enum WatchSuggestedStrengthRefreshPolicy {
    /// Build once on first appearance. A SwiftUI body update must not blank an
    /// already visible Lift preview; only a genuinely newer phone mirror does.
    public static func shouldGenerate(lastRevision: String?, currentRevision: String?,
                                      hasLaunch: Bool) -> Bool {
        guard hasLaunch else { return true }
        return lastRevision != currentRevision
    }
}

public struct WatchLiftWhyExercise: Equatable, Sendable, Identifiable {
    public let exerciseName: String
    public let whyExercise: String
    public let whySetRep: String

    public var id: String { exerciseName }

    public init(exerciseName: String, whyExercise: String, whySetRep: String) {
        self.exerciseName = exerciseName
        self.whyExercise = whyExercise
        self.whySetRep = whySetRep
    }
}

/// Read-only presentation of the shared coach rationale for the Watch Lift
/// preview. No reasoning is recomputed on the Watch.
public struct WatchLiftWhyPresentation: Equatable, Sendable {
    public static let title = "Why this workout"
    public var title: String { Self.title }

    public let whyWorkout: String
    public let exercises: [WatchLiftWhyExercise]

    public init?(rationale: SuggestedWorkoutRationale?) {
        guard let rationale else { return nil }
        self.whyWorkout = rationale.whyWorkout
        self.exercises = rationale.exercises.map {
            WatchLiftWhyExercise(exerciseName: $0.exerciseName,
                                 whyExercise: $0.whyExercise,
                                 whySetRep: $0.whySetRep)
        }
    }
}

/// Defense in depth for the suggestion UI: even if a generator ever returns a
/// movement that is already in the workout, the Watch never presents it as a
/// new suggestion.
public enum WatchExerciseSuggestionGuard {
    public static func isAlreadyInWorkout(_ name: String, activeNames: [String]) -> Bool {
        let key = ExerciseSuggestionExclusionKey.forName(name)
        let dedup = ExerciseLibrary.dedupKey(name)
        return activeNames.contains {
            ExerciseSuggestionExclusionKey.forName($0) == key
                || ExerciseLibrary.dedupKey($0) == dedup
        }
    }
}

public enum WatchAddExerciseSuggestionPresentation {
    public static let pageTitle = "Add Exercise"
    public static let sectionTitle = "Suggested"
    public static let customRowTitle = "Add Custom"
    public static let rowAccessibilityHint = "Add exercise"
    public static let rowIdentifierPrefix = "watchAddExercise.suggested."
}

/// "Z1"…"Z5" for the live HR badge, using the same shared zone bands as every
/// other cardio surface. nil when there is no sample or no usable max HR.
public enum WatchHeartRateZoneText {
    public static func code(bpm: Double?, maxHR: Double) -> String? {
        guard let bpm, bpm > 0, maxHR > 0 else { return nil }
        return "Z\(CardioMath.hrZone(bpm: bpm, maxHR: maxHR))"
    }
}

public enum WatchPhasePresentation {
    public static var warmUpTitle: String { featureText("Warm-up") }
    public static var coolDownTitle: String { featureText("Cool Down") }
    public static let endSystemImage = "stop.fill"
}

/// Sets and cardio values shown as the two rings on the active-workout Summary
/// page. Progress is clamped and division-safe so an empty session is stable.
public struct WatchLiveSummaryPresentation: Equatable, Sendable {
    public let setsCompleted: Int
    public let setsPlanned: Int
    public let cardioMinutes: Int
    public let setsProgress: Double
    public let cardioProgress: Double

    public static func make(setsCompleted: Int, setsPlanned: Int,
                            cardioMinutes: Double,
                            cardioTargetMinutes: Double = 30) -> Self {
        let completed = max(0, setsCompleted)
        let planned = max(0, setsPlanned)
        let setTarget = max(planned, completed, 1)
        let minutes = max(0, cardioMinutes)
        let cardioTarget = max(cardioTargetMinutes, 1)
        return Self(
            setsCompleted: completed,
            setsPlanned: planned,
            cardioMinutes: Int(minutes.rounded()),
            setsProgress: min(1, Double(completed) / Double(setTarget)),
            cardioProgress: min(1, minutes / cardioTarget))
    }
}

public enum WatchWarmUpControlPresentation {
    public static let skipSystemImage = "chevron.forward.2"
    public static let addOneMinuteLabel = "+1"

    public static func pauseSystemImage(isPaused: Bool) -> String {
        isPaused ? "play.fill" : "pause.fill"
    }
}

public enum WatchSetEntryPresentation {
    /// The Log action is a black checkmark on the green action tile.
    public static let logButtonSystemImage = "checkmark"
    public static let repsUnit = String(localized: "reps", bundle: FeatureLocalization.bundle)
    /// Tight spacing between the small header rows.
    public static let headerSpacing: Double = 4
    /// Small separation below the header and above the weight/reps row; the
    /// row itself sits tight to the space below it.
    public static let fieldTopSpacing: Double = 3
    /// Shared height for the weight/reps fields and the RPE/RIR buttons so
    /// the effort controls line up exactly with the metric fields.
    public static let metricFieldMinHeight: Double = 44
}

/// Elapsed / remaining copy for the Watch strength controls page. The old
/// rings pushed the rest of the page past the edge; time plus the existing
/// controls is the information the owner asked for.
public struct WatchStrengthControlsTimePresentation: Equatable, Sendable {
    public let elapsedText: String
    public let remainingText: String?
    public let elapsedSeconds: Int
    public let remainingSeconds: Int?

    public static func make(elapsed: TimeInterval,
                            plannedDurationSeconds: TimeInterval? = nil) -> Self {
        let elapsed = max(0, elapsed)
        let elapsedSeconds = Int(elapsed.rounded(.down))
        let target = plannedDurationSeconds.flatMap { $0 > 0 ? $0 : nil }
        let remaining = target.map { max(0, $0 - elapsed) }
        return Self(
            elapsedText: format(elapsedSeconds),
            remainingText: remaining.map { format(Int($0.rounded(.up))) },
            elapsedSeconds: elapsedSeconds,
            remainingSeconds: remaining.map { Int($0.rounded(.up)) })
    }

    private static func format(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }
}

public enum WatchStrengthControlsPresentation {
    public static let title = "Workout"
    /// Only a small margin when the pause explanation is actually present.
    public static let pauseReasonTopPadding: Double = 2
    public static let finishConfirmationTitle = "End Workout?"
    public static let finishCoolDownTitle = "Cool Down"
    public static let finishEndNowTitle = "End Workout"
    public static let finishCancelTitle = "Cancel"
}

public enum WatchPartnerDirectory {
    /// Every partner the Partners screen lists, once each. The order does not
    /// change when someone is checked, so rows never move under a finger.
    public static func roster(known: [String], inWorkout: [String]) -> [String] {
        addable(allNames: known + inWorkout, currentNames: [])
    }

    /// Names the user has trained with before that are not already in this
    /// workout's rotation. Case/whitespace variants count as the same person.
    public static func addable(allNames: [String], currentNames: [String]) -> [String] {
        var taken = Set(currentNames.map(key))
        var result: [String] = []
        for raw in allNames {
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let nameKey = key(name)
            guard taken.insert(nameKey).inserted else { continue }
            result.append(name)
        }
        return result
    }

    private static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
