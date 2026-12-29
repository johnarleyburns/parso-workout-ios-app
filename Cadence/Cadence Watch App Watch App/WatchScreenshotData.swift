#if DEBUG
import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Deterministic content for the full-interface screenshot catalogue. Everything
/// here feeds the real SwiftUI views; nothing is a mock image or snapshot.
enum WatchScreenshotData {
    static let strengthExercises = ["Bench Press", "Barbell Row", "Barbell Curl"]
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
            PlannedExercisePrescription(exerciseName: "Barbell Curl", sets: sets),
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
                performers: [.owner()]))
    }

    static var rationale: SuggestedWorkoutRationale {
        SuggestedWorkoutRationale(
            whyWorkout: "Balances a horizontal push with a pull today.",
            exercises: [
                SuggestedExerciseRationale(
                    exerciseName: "Bench Press",
                    whyExercise: "Covers the chest efficiently.",
                    whySetRep: "Three sets of eight."),
            ])
    }

    static var launch: WatchLiftLaunch {
        WatchLiftLaunch(title: "Coach's Pick",
                        exerciseNames: strengthExercises,
                        repLadder: repLadder,
                        planPayload: planPayload,
                        rationale: rationale)
    }

    static var partneredLaunch: WatchLiftLaunch {
        let payload = WatchPlanPayload(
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
        return WatchLiftLaunch(title: "Upper Strength",
                               exerciseNames: strengthExercises,
                               repLadder: repLadder,
                               planPayload: payload,
                               rationale: rationale)
    }

    static var suggestedLaunch: WatchLiftLaunch {
        launch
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
            yogaMinutes: 60, yogaTargetMinutes: 150,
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

    /// A made-up lap for the map page.
    /// The first 1.3 miles of the Central Park loop in New York, from Columbus Circle.
    static let route: [LocationFix] = {
        let road: [(Double, Double)] = [
            (40.76855, -73.98060), (40.76790, -73.97690), (40.76875, -73.97390), (40.77080, -73.97230),
            (40.77330, -73.97060), (40.77560, -73.96870), (40.77790, -73.96660), (40.78020, -73.96480),
        ]
        func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ t: Double) -> Double {
            let square = (2 * a - 5 * b + 4 * c - d) * t * t
            let cube = (3 * b - a - 3 * c + d) * t * t * t
            return 0.5 * (2 * b + (c - a) * t + square + cube)
        }
        var fixes: [LocationFix] = []
        for index in 0..<(road.count - 1) {
            let before = road[max(0, index - 1)], from = road[index]
            let to = road[index + 1], after = road[min(road.count - 1, index + 2)]
            for step in 0..<15 {
                let t = Double(step) / 15
                fixes.append(LocationFix(t: Double(fixes.count) * 7, lat: curve(before.0, from.0, to.0, after.0, t),
                                         lon: curve(before.1, from.1, to.1, after.1, t),
                                         elevation: 24, horizontalAccuracy: 5))
            }
        }
        return fixes
    }()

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
        metrics.currentPaceSecPerKm = 352
        metrics.currentSpeedMPS = 2.84
        metrics.hrBPM = 142
        metrics.hrZone = 3
        metrics.lapCount = 4
        metrics.manualLapCount = 4
        return metrics
    }

    static func cardioLapsMetrics(settings: AppSettings) -> CardioMetricsModel {
        let metrics = cardioMetrics(settings: settings)
        metrics.lapCount = 3
        metrics.manualLapCount = 3
        metrics.lapStartElapsed = 720
        metrics.previousLapSeconds = 240
        return metrics
    }

    static func cardioSwimMetrics(settings: AppSettings) -> CardioMetricsModel {
        let metrics = CardioMetricsModel(kind: .swim, unit: settings.unit,
                                         distanceUnit: settings.distanceUnit,
                                         heartRateEnabled: true, gpsEnabled: false)
        metrics.elapsed = 600
        metrics.distanceMeters = 500
        metrics.lapCount = 20
        metrics.hrBPM = 128
        metrics.hrZone = 2
        return metrics
    }

    static func cardioSavedSummary() -> WatchWorkoutManager.SavedWorkoutSummary {
        WatchWorkoutManager.SavedWorkoutSummary(
            duration: 1800, avgHR: 142, maxHR: 168, distanceMeters: 5100,
            hrSamples: hrSamples(duration: 1800, base: 142))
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

    static var boxingPlan: IntervalPlan {
        IntervalPlan.boxing(rounds: 6, round: 180, rest: 60)
    }

    static var yogaSunrisePlan: YogaRoutinePlan {
        let base = yogaPlan
        let pose = base.steps[0].pose
        return YogaRoutinePlan(
            id: "screenshot-sunrise-salute", title: "Sunrise Salute",
            summary: "A gentle standing flow to wake up the body.",
            level: "beginner",
            steps: [
                .init(id: 0, pose: pose, holdSeconds: 300, side: "none",
                      cue: "Reach tall", section: "warmup"),
                .init(id: 1, pose: base.steps[1].pose, holdSeconds: 300, side: "none",
                      cue: "Fold and breathe", section: "main"),
            ])
    }

    static var yogaChairPlan: YogaRoutinePlan {
        let base = yogaPlan
        let pose = base.steps[0].pose
        return YogaRoutinePlan(
            id: "screenshot-chair-yoga", title: "Chair Yoga",
            summary: "Seated poses for mobility and breath.",
            level: "beginner",
            steps: [
                .init(id: 0, pose: pose, holdSeconds: 900, side: "none",
                      cue: "Sit tall and breathe", section: "warmup"),
                .init(id: 1, pose: base.steps[1].pose, holdSeconds: 900, side: "none",
                      cue: "Fold forward gently", section: "main"),
            ])
    }

    static var routineUpperStrength: WorkoutPlan {
        WorkoutPlan(
            id: "screenshot-upper-strength", name: "Upper Strength",
            source: .strengthPreset, scheme: .strength,
            items: [
                PlanItem(id: 0, movement: "Bench Press", reps: 8, targetSets: 3),
                PlanItem(id: 1, movement: "Barbell Row", reps: 8, targetSets: 3),
                PlanItem(id: 2, movement: "Barbell Curl", reps: 8, targetSets: 3),
            ],
            flexibleScheme: true)
    }

    static var routineFullBody: WorkoutPlan {
        WorkoutPlan(
            id: "screenshot-full-body", name: "Full Body",
            source: .strengthPreset, scheme: .strength,
            items: [
                PlanItem(id: 0, movement: "Back Squat", reps: 8, targetSets: 3),
                PlanItem(id: 1, movement: "Bench Press", reps: 8, targetSets: 3),
                PlanItem(id: 2, movement: "Barbell Row", reps: 8, targetSets: 3),
                PlanItem(id: 3, movement: "Overhead Press", reps: 8, targetSets: 3),
                PlanItem(id: 4, movement: "Deadlift", reps: 5, targetSets: 3),
            ],
            flexibleScheme: true)
    }

    static var routineLegDay: WorkoutPlan {
        WorkoutPlan(
            id: "screenshot-leg-day", name: "Leg day",
            source: .strengthPreset, scheme: .strength,
            items: [
                PlanItem(id: 0, movement: "Back Squat", reps: 8, targetSets: 3),
                PlanItem(id: 1, movement: "Romanian Deadlift", reps: 8, targetSets: 3),
                PlanItem(id: 2, movement: "Leg Press", reps: 10, targetSets: 3),
                PlanItem(id: 3, movement: "Lying Leg Curl", reps: 12, targetSets: 3),
            ],
            flexibleScheme: true)
    }

    static var cardioRow: WatchMyWorkoutRow? {
        let start = Calendar.current.startOfDay(for: Date().addingTimeInterval(-2 * 86_400))
        let input = WatchMyWorkouts.CardioInput(
            id: UUID(), title: "Morning Run", type: CardioType.run.rawValue,
            start: start, end: start.addingTimeInterval(1800),
            distanceMeters: 5100, importLabel: nil, hasRichSummary: true)
        return WatchMyWorkouts.rows(plan: nil, history: [], cardio: [input]).first
    }

    static func cardioHistorySummary(profile: CardioIntensityProfile) -> WatchWorkoutHistorySummary {
        let start = Calendar.current.startOfDay(for: Date().addingTimeInterval(-2 * 86_400))
        let samples = hrSamples(duration: 1800, base: 146)
        return WatchWorkoutHistorySummary(
            id: UUID(), kind: .cardio, title: "Morning Run",
            start: start, end: start.addingTimeInterval(1800),
            hrSamples: samples, averageBPM: 146, maximumBPM: 168,
            minuteSummary: WatchStrengthHRCoverage.summary(
                samples: WatchWorkoutHistorySummary.normalized(samples),
                duration: 1800, profile: profile),
            cardioType: CardioType.run.rawValue, distanceMeters: 5100)
    }

    static var yogaPlan: YogaRoutinePlan {
        let mountainText = YogaPoseText(
            name: "Mountain", aliases: [],
            instructions: "Stand with feet parallel, hip-width or together, weight even on both feet. Soften the knees slightly and lengthen the spine as if a string lifts the crown. Roll the shoulders back and down; arms rest by the sides with palms open. To exit, simply step into your next shape or bend the knees and fold.",
            cues: ["Root through all four corners of the feet", "Soften knees and lift the crown"],
            modifications: ["Feet hip-width if balance feels unsteady"],
            avoidIf: ["dizziness or unsteady balance"], breathCue: "Breathe steadily; lengthen on the inhale.")
        let mountainMedia = YogaMedia(
            mediaID: "wikimedia-mountain", file: "thumbs/wikimedia-mountain.jpg",
            author: "Kennguru", license: "CC-BY-3.0",
            licenseURL: "https://creativecommons.org/licenses/by/3.0/",
            filePageURL: "https://commons.wikimedia.org/wiki/File:Tadasana_Yoga-Asana_Nina-Mel.jpg",
            attribution: "\"File:Tadasana Yoga-Asana Nina-Mel.jpg\" by Kennguru, CC-BY-3.0, via Wikimedia Commons.")
        let mountain = YogaPose(
            id: "mountain", englishName: "Mountain",
            sanskritName: "Tadasana", category: "standing", defaultHoldSeconds: 45,
            media: mountainMedia, text: ["en": mountainText], locales: ["en"])
        let dogText = YogaPoseText(
            name: "Downward Dog", aliases: [],
            instructions: "Start on hands and knees. Tuck your toes, lift your hips, and reach through both arms while letting your head relax. To exit, lower both knees to the mat and return to hands and knees.",
            cues: ["Hands shoulder-width", "Hips reach up and back"],
            modifications: ["Bend knees", "Widen stance"],
            avoidIf: ["Uncontrolled high blood pressure — keep head higher"],
            breathCue: "Long soft breaths; jaw relaxed.")
        let dogMedia = YogaMedia(
            mediaID: "wikimedia-downward-facing-dog",
            file: "thumbs/wikimedia-downward-facing-dog.jpg",
            author: "Iveto", license: "CC-BY-3.0",
            licenseURL: "https://creativecommons.org/licenses/by/3.0",
            filePageURL: "https://commons.wikimedia.org/wiki/File:Downward-Facing-Dog.JPG",
            attribution: "\"File:Downward-Facing-Dog.JPG\" by Iveto, CC-BY-3.0, via Wikimedia Commons.")
        let dog = YogaPose(
            id: "downward-facing-dog", englishName: "Downward Dog",
            sanskritName: "Adho Mukha Shvanasana", category: "floor", defaultHoldSeconds: 60,
            media: dogMedia, text: ["en": dogText], locales: ["en"])
        return YogaRoutinePlan(
            id: "screenshot-morning-flow", title: "Morning Flow",
            summary: "Gentle standing poses to wake up the body and breath.",
            level: "beginner",
            steps: [
                .init(id: 0, pose: mountain, holdSeconds: 45, side: "none",
                      cue: "Root down through all four corners of the feet", section: "warmup"),
                .init(id: 1, pose: dog, holdSeconds: 60, side: "none",
                      cue: "Lift your hips and lengthen your spine", section: "main"),
            ],
            media: YogaMedia(
                mediaID: "wikimedia-downward-facing-dog",
                file: "thumbs/wikimedia-downward-facing-dog.jpg",
                author: dogMedia.author, license: dogMedia.license,
                licenseURL: dogMedia.licenseURL, filePageURL: dogMedia.filePageURL,
                attribution: dogMedia.attribution))
    }
}
#endif
