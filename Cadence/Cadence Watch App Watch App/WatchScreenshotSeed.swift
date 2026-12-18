#if DEBUG
import Foundation
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures

extension WatchScreenshotSupport {
    /// Seeds the extra people, history, and Watch-local mirror used by the
    /// full-interface catalogue. Only the Debug catalogue/marketing launch path
    /// reaches this; Release builds never compile it.
    @MainActor
    static func seedCatalogFixturesIfRequested(in context: ModelContext) {
        guard isCatalogAutoLaunch || interfaceScreen != nil else { return }
        let defaults = UserDefaults.standard
        let catalogMarker = "watch.screenshot.catalog.seed.v1"
        guard !defaults.bool(forKey: catalogMarker) else { return }
        do {
            try WorkoutRepository.seedStarterLibraryIfNeeded(context)
            _ = try WorkoutRepository.findOrCreatePerson(named: "Alex", in: context)
            _ = try WorkoutRepository.findOrCreatePerson(named: "Sam", in: context)
            let now = Date()
            let profile = CardioIntensityProfile.resolved(age: 30)
            let strengthSamples = WatchScreenshotData.hrSamples(duration: 45 * 60, base: 124)
            let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
            if let prior = sessions.first(where: {
                $0.title == "Upper Strength" && $0.endedAt != nil
            }) {
                prior.hrSamplePoints = strengthSamples
            }
            let cardioSamples = WatchScreenshotData.hrSamples(duration: 1800, base: 146)
            let start = Calendar.current.startOfDay(for: now.addingTimeInterval(-2 * 86_400))
            let summary = WatchWorkoutHistorySummary(
                id: UUID(), kind: .cardio, title: "Morning Run",
                start: start, end: start.addingTimeInterval(1800),
                hrSamples: cardioSamples,
                averageBPM: 146, maximumBPM: 168,
                minuteSummary: WatchStrengthHRCoverage.summary(
                    samples: WatchWorkoutHistorySummary.normalized(cardioSamples),
                    duration: 1800, profile: profile),
                cardioType: CardioType.run.rawValue,
                distanceMeters: 5100)
            let record = WatchCardioHistoryRecord(
                id: UUID(), typeRaw: CardioType.run.rawValue,
                title: "Morning Run", start: start,
                end: start.addingTimeInterval(1800),
                distanceMeters: 5100,
                summaryData: try summary.encoded())
            context.insert(record)
            try context.save()
            seedCatalogMirror(now: now)
            defaults.set(true, forKey: catalogMarker)
        } catch {
            // Screenshot-only fixtures; a failed seed must never affect the app.
        }
    }

    /// Writes a deterministic 12-week mirror so the locally generated Lift and
    /// cardio suggestion screens have real, ready content on a simulator.
    private static func seedCatalogMirror(now: Date) {
        let schedule = CoachSchedulePreferences.default
        let context = SuggestedWorkoutEngineContext(asOf: now)
        let coach = WatchMesocycleMirror.CoachSettings(
            trainingGoal: .hypertrophy,
            experience: .intermediate,
            preferredStyle: .fitness,
            schedule: schedule,
            trackedGroups: schedule.trackedMuscleGroups,
            preferredSetsPerExercise: 3,
            unit: .kilograms,
            warmupMinutes: 5,
            cooldownMinutes: 5,
            engineContext: context,
            excludedCardioTypes: [],
            excludedHIITProtocolIDs: [],
            weeklyCardioTargetMinutes: WeeklyCardioProgress.target)
        let definitions: [(String, String, [String], [String])] = [
            ("bench", "Bench Press", ["chest"], ["triceps", "shoulders"]),
            ("cablefly", "Cable Fly", ["chest"], []),
            ("row", "Barbell Row", ["lats"], ["biceps", "middle_back"]),
            ("pulldown", "Lat Pulldown", ["lats"], ["biceps"]),
            ("ohp", "Overhead Press", ["shoulders"], ["triceps"]),
            ("squat", "Back Squat", ["quadriceps"], ["glutes", "hamstrings"]),
            ("rdl", "Romanian Deadlift", ["hamstrings"], ["glutes", "lower_back"]),
            ("deadlift", "Deadlift", ["hamstrings", "glutes"], ["lats", "traps"]),
            ("curl", "Hammer Curl", ["biceps"], ["forearms"]),
            ("triceps", "Machine Triceps Extension", ["triceps"], []),
            ("dbpress", "Dumbbell Bench Press", ["chest"], ["triceps", "shoulders"]),
            ("pullup", "Pull-Up", ["lats"], ["biceps"]),
        ]
        let candidates = definitions.map { entry in
            SuggestedExerciseCandidate(
                id: entry.0, name: entry.1, mechanics: .compound,
                primaryMuscles: entry.2, secondaryMuscles: entry.3,
                isPersonalized: true)
        }
        let exercises = Dictionary(uniqueKeysWithValues: definitions.map { entry in
            (entry.0, WatchMesocycleMirror.Exercise(id: entry.0, name: entry.1,
                                                    primaryMuscles: entry.2,
                                                    secondaryMuscles: [],
                                                    volumeEligible: true))
        })
        let cardio: [WatchMesocycleMirror.CardioSession] = [
            .init(id: UUID(), type: .run, durationMinutes: 30,
                  moderateEquivalentMinutes: 30, intensity: .moderate,
                  isInterval: false, isIndoor: false, start: now.addingTimeInterval(-86_400)),
            .init(id: UUID(), type: .cycle, durationMinutes: 45,
                  moderateEquivalentMinutes: 45, intensity: .moderate,
                  isInterval: false, isIndoor: true, start: now.addingTimeInterval(-3 * 86_400)),
            .init(id: UUID(), type: .walk, durationMinutes: 25,
                  moderateEquivalentMinutes: 25, intensity: .light,
                  isInterval: false, isIndoor: false, start: now.addingTimeInterval(-2 * 86_400)),
        ]
        let mirror = WatchMesocycleMirror(
            generatedAt: now,
            coachSettings: coach,
            allTimeWorkoutCount: 1,
            allTimeWorkingSetCount: 3,
            recentlyCompletedCandidateIDs: [],
            mostRecentExerciseWorkingSets: nil,
            strengthSessions: [],
            exercises: exercises,
            candidates: candidates,
            cardioSessions: cardio)
        let data = (try? PropertyListEncoder().encode(mirror)) ?? Data()
        let envelope = WatchMesocycleEnvelope(
            revision: WatchMesocycleHash.make(data), mirror: mirror)
        let storage = FileWatchMesocycleMirrorStorage(url: WatchMesocycleMirrorStore.defaultURL())
        if let encoded = try? WatchMesocycleCodec.encode(envelope) {
            try? storage.saveData(encoded)
        }
    }
}
#endif
