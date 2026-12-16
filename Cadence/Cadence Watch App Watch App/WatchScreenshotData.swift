#if DEBUG
import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Deterministic content for the full-interface screenshot catalogue. Everything
/// here feeds the real SwiftUI views; nothing is a mock image or snapshot.
enum WatchScreenshotData {
    static let strengthExercises = ["Bench Press", "Barbell Row"]
    static let repLadder = [8, 8, 8]
    static let citationIDs = ["hiitVo2max", "tabata1996"]

    static var citations: [Citation] {
        citationIDs.compactMap { CitationRegistry.citation(forId: $0) }
    }

    static let citationClaim = "High-intensity intervals improve cardiorespiratory fitness — backs HIIT prescriptions."

    static func hrSamples(duration: TimeInterval, base: Double) -> [HRSamplePoint] {
        let end = max(60, duration)
        return stride(from: 0.0, through: end, by: 5.0).map { t in
            HRSamplePoint(t: t, bpm: base + 14 * sin(t / 55) + 4 * sin(t / 17))
        }
    }

    static var repsPrescriptions: [PlannedExercisePrescription] {
        let sets = repLadder.map { PlannedSetPrescription(targetReps: $0) }
        return [
            PlannedExercisePrescription(exerciseName: "Bench Press", sets: sets),
            PlannedExercisePrescription(exerciseName: "Barbell Row", sets: sets),
        ]
    }

    static var planPayload: WatchPlanPayload {
        WatchPlanPayload(
            planSessionID: UUID(),
            title: "Upper Strength",
            strength: .init(
                exerciseNames: strengthExercises,
                repLadder: repLadder,
                prescriptions: repsPrescriptions,
                performers: [
                    .owner(),
                    .init(id: "alex", displayName: "Alex", isOwner: false),
                ]))
    }

    static var rationale: SuggestedWorkoutRationale {
        SuggestedWorkoutRationale(
            whyWorkout: "Today balances a horizontal push with a horizontal pull so the upper body is trained evenly while the weekly chest and back sets stay within target.",
            exercises: [
                SuggestedExerciseRationale(
                    exerciseName: "Bench Press",
                    whyExercise: "A compound press that covers the chest efficiently.",
                    whySetRep: "Three sets of eight keeps the load challenging with clean reps."),
                SuggestedExerciseRationale(
                    exerciseName: "Barbell Row",
                    whyExercise: "Pulls the back and balances the pressing volume today.",
                    whySetRep: "Three sets of eight matches the press for balanced upper-body work."),
            ])
    }

    static var launch: WatchLiftLaunch {
        WatchLiftLaunch(title: "Upper Strength",
                        exerciseNames: strengthExercises,
                        repLadder: repLadder,
                        planPayload: planPayload,
                        rationale: rationale)
    }

    static var whyPresentation: WatchLiftWhyPresentation? {
        WatchLiftWhyPresentation(rationale: rationale)
    }

    static var todayPlan: WatchSync.TodayPlan {
        let session = WatchSync.TodayPlan.Session(
            id: "today-upper-strength",
            kind: .strength,
            label: "Upper Strength",
            exerciseNames: strengthExercises,
            repLadder: repLadder,
            planPayload: planPayload,
            adviceNote: "Press and row balance today so the upper body is trained evenly.",
            adviceCitationIDs: ["volumeDoseResponse"])
        return WatchSync.TodayPlan(sessions: [session], updatedAt: Date())
    }

    static var plannedRow: WatchMyWorkoutRow? {
        WatchMyWorkouts.rows(plan: todayPlan, history: []).first
    }

    static var weekSummary: WatchSync.WeekSummary {
        let targets = Dictionary(uniqueKeysWithValues: MuscleGroup.defaultTracked.map { ($0.rawValue, 12.0) })
        let sets: [MuscleGroup: Double] = [
            .chest: 7, .lats: 6, .shoulders: 5, .triceps: 4, .biceps: 3,
            .quadriceps: 6, .hamstrings: 4, .glutes: 5, .abdominals: 3,
        ]
        return WatchSync.WeekSummary(
            sets: 23, setsMinimum: 12, setsTarget: 24,
            cardioMinutes: 145, cardioTargetMinutes: 300,
            updatedAt: Date(),
            muscleSets: Dictionary(uniqueKeysWithValues: sets.map { ($0.key.rawValue, $0.value) }),
            muscleTargets: targets)
    }

    static var fallbackRow: WatchMyWorkoutRow? {
        let start = Date().addingTimeInterval(-86_400)
        let input = WatchMyWorkouts.CardioInput(
            id: UUID(), title: "Imported Run", type: CardioType.run.rawValue,
            start: start, end: start.addingTimeInterval(1800),
            distanceMeters: 5000, importLabel: "Imported from Apple Health",
            hasRichSummary: false)
        return WatchMyWorkouts.rows(plan: nil, history: [], cardio: [input]).first
    }

    static var cardioSpec: WorkoutConfigurationSpec {
        WorkoutConfigurationSpec(kind: .run, location: .outdoor, heartRateEnabled: true,
                                 plannedDurationSeconds: 1800, targetZone: 3)
    }

    static func cardioMetrics(settings: AppSettings) -> CardioMetricsModel {
        let metrics = CardioMetricsModel(kind: .run, unit: settings.unit,
                                         distanceUnit: settings.distanceUnit,
                                         heartRateEnabled: true, gpsEnabled: true)
        metrics.elapsed = 754
        metrics.distanceMeters = 2140
        metrics.currentPaceSecPerKm = 300
        metrics.currentSpeedMPS = 3.33
        metrics.hrBPM = 142
        metrics.hrZone = 3
        metrics.lapCount = 4
        metrics.manualLapCount = 4
        return metrics
    }

    static func cardioSavedSummary() -> WatchWorkoutManager.SavedWorkoutSummary {
        WatchWorkoutManager.SavedWorkoutSummary(
            duration: 754, avgHR: 146, maxHR: 168, distanceMeters: 2140,
            hrSamples: hrSamples(duration: 754, base: 146))
    }

    static func strengthHistorySummary(profile: CardioIntensityProfile) -> WatchWorkoutHistorySummary {
        let now = Date()
        let start = now.addingTimeInterval(-2520)
        let samples = hrSamples(duration: 2520, base: 124)
        let avg = samples.map(\.bpm).reduce(0, +) / Double(max(1, samples.count))
        let benchSets = repLadder.map { reps in
            WatchWorkoutHistorySummary.SetLine(weightKg: 80, reps: reps, rpe: 8,
                                               isWarmup: false, performerID: nil)
        }
        let rowSets = repLadder.map { reps in
            WatchWorkoutHistorySummary.SetLine(weightKg: 60, reps: reps, rpe: 8,
                                               isWarmup: false, performerID: nil)
        }
        return WatchWorkoutHistorySummary(
            id: UUID(), kind: .strength, title: "Upper Strength",
            start: start, end: now, hrSamples: samples,
            averageBPM: avg, maximumBPM: samples.map(\.bpm).max(),
            minuteSummary: WatchStrengthHRCoverage.summary(
                samples: WatchWorkoutHistorySummary.normalized(samples),
                duration: 2520, profile: profile),
            workingSetCount: 6, totalVolumeKg: 80 * 8 * 3 + 60 * 8 * 3,
            exercises: [
                .init(name: "Bench Press", sets: benchSets),
                .init(name: "Barbell Row", sets: rowSets),
            ])
    }

    static var yogaPlan: YogaRoutinePlan {
        let mountainText = YogaPoseText(
            name: "Mountain Pose", aliases: [], instructions: "Stand tall with feet grounded.",
            cues: ["Root down through all four corners of the feet", "Lengthen the spine"],
            modifications: [], avoidIf: [], breathCue: "Breathe slowly through the nose.")
        let mountain = YogaPose(
            id: "screenshot-mountain", englishName: "Mountain Pose",
            sanskritName: "Tadasana", category: "standing", defaultHoldSeconds: 45,
            media: nil, text: ["en": mountainText], locales: ["en"])
        let dogText = YogaPoseText(
            name: "Downward-Facing Dog", aliases: [], instructions: "Lift the hips into an inverted V.",
            cues: ["Lift your hips and lengthen your spine", "Relax the neck between the arms"],
            modifications: [], avoidIf: [], breathCue: "Inhale to lengthen, exhale to soften.")
        let dog = YogaPose(
            id: "screenshot-dog", englishName: "Downward-Facing Dog",
            sanskritName: "Adho Mukha Svanasana", category: "standing", defaultHoldSeconds: 60,
            media: nil, text: ["en": dogText], locales: ["en"])
        return YogaRoutinePlan(
            id: "screenshot-morning-flow", title: "Morning Flow",
            summary: "Gentle standing poses to wake up the body and breath.",
            level: "beginner",
            steps: [
                .init(id: 0, pose: mountain, holdSeconds: 45, side: "none",
                      cue: "Root down through all four corners of the feet", section: "warmup"),
                .init(id: 1, pose: dog, holdSeconds: 60, side: "none",
                      cue: "Lift your hips and lengthen your spine", section: "main"),
            ])
    }
}
#endif
