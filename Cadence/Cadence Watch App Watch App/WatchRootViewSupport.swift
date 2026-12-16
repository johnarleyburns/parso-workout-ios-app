import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct ActiveIntervalSession {
    let plan: IntervalPlan
    let kind: String
    /// The cardio modality this interval session belongs to (Run, Swim, Boxing…).
    var type: CardioType = .hiit
    /// Location/GPS/HR chosen on the setup screen. nil keeps the legacy HIIT
    /// behaviour for planned or suggested interval workouts.
    var spec: WorkoutConfigurationSpec?
    /// Set only when started from a user-scheduled occurrence.
    var scheduledOccurrence: WatchScheduledOccurrenceProvenance? = nil
}

extension WatchRootView {
    func cardioType(from raw: String?) -> CardioType {
        guard let raw, let type = CardioType(rawValue: raw) else { return .other }
        return type
    }

    var sessionOwnership: WatchSessionOwnership.Verdict {
        watchManager.sessionOwnership(hasResumableStrength: resumableStrengthSession != nil)
    }

    var needsHealthAccess: Bool { !watchManager.workoutShareAuthorized && !watchManager.isActive }

    var hero: WatchTodayHero {
        let resume = resumableStrengthSession.map { session in
            WatchTodayHeroBuilder.ResumeInput(
                title: session.title.isEmpty ? String(localized: "Workout") : session.title,
                startedAt: session.orderedSets.map(\.completedAt).max() ?? session.date,
                exercises: Self.loggedPerExercise(session),
                plannedSets: Dictionary(session.plannedPrescriptions.map {
                    ($0.exerciseName, $0.sets.filter { $0.kind != .warmup }.count) }, uniquingKeysWith: { a, _ in a }))
        }
        return WatchTodayHeroBuilder.make(
            resume: resume,
            plan: watchManager.todayPlan,
            synced: watchManager.lastPhoneSyncAt != nil)
    }

    static func loggedPerExercise(_ session: WorkoutSession) -> [(name: String, sets: Int)] {
        var order: [String] = []
        var counts: [String: Int] = [:]
        for set in session.orderedSets where !set.isWarmup {
            let name = set.exercise?.name ?? ""
            if counts[name] == nil { order.append(name) }
            counts[name, default: 0] += 1
        }
        return order.map { ($0, counts[$0] ?? 0) }
    }

    func intervalSetupModel(kind: String) -> IntervalSetupModel {
        let isHIITOrBoxing = kind.lowercased() == "hiit" || kind.lowercased() == "boxing"
        let syncedWarmup = isHIITOrBoxing ? nil : (watchManager.lastPhoneSyncAt == nil ? nil : watchAppSettings.warmupMinutes * 60)
        let syncedCooldown = isHIITOrBoxing ? nil : (watchManager.lastPhoneSyncAt == nil ? nil : watchAppSettings.cooldownMinutes * 60)
        return IntervalSetupModel(kind: kind, warmupSeconds: syncedWarmup, cooldownSeconds: syncedCooldown)
    }
}
