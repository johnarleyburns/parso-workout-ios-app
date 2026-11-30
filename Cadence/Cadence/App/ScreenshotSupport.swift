import Foundation
import SwiftData
import CadenceCore

/// Debug-only data for the reproducible iPad screenshot workflow. Production
/// launches never take this path, and the seeding helpers compile only in Debug.
enum ScreenshotSupport {
    private static let seedMarker = "screenshot.seed.v1"

    @MainActor
    static func seedIfRequested(container: ModelContainer) {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-CadenceScreenshotSeed") else { return }
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: seedMarker) else { return }

        let context = ModelContext(container)
        do {
            try WorkoutRepository.seedStarterLibraryIfNeeded(context)
            try seed(context)
            try context.save()
            defaults.set(true, forKey: seedMarker)
        } catch {
            // Screenshot-only convenience; a failed seed must not affect the app.
        }
        #endif
    }

    #if DEBUG
    @MainActor
    private static func seed(_ context: ModelContext) throws {
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        func exercise(_ needle: String) -> Exercise? {
            exercises.first { $0.name.localizedCaseInsensitiveContains(needle) }
        }

        let now = Date()
        let plans: [(String, TimeInterval, [(String, Double, [Int])])] = [
            ("Upper Strength", -3 * 3600, [
                ("Bench Press", 80, [8, 8, 7]),
                ("Overhead Press", 50, [8, 8, 7]),
                ("Barbell Row", 60, [10, 10, 9]),
            ]),
            ("Lower Strength", -2 * 3600, [
                ("Squat", 110, [6, 6, 6]),
                ("Deadlift", 140, [5, 5]),
                ("Walking Lunge", 20, [12, 12]),
            ]),
            ("Full Body", -1 * 3600, [
                ("Bench Press", 82.5, [6, 6, 5]),
                ("Squat", 112.5, [5, 5, 5]),
                ("Barbell Row", 62.5, [8, 8, 8]),
            ]),
        ]

        for (title, offset, movements) in plans {
            let start = now.addingTimeInterval(offset)
            let session = WorkoutSession(
                title: title,
                date: start,
                endedAt: start.addingTimeInterval(45 * 60),
                isLogged: true,
                updatedAt: start,
                originDevice: "screenshot")
            session.plannedExerciseNames = movements.map { $0.0 }
            context.insert(session)

            var order = 0
            for (name, weight, reps) in movements {
                guard let exercise = exercise(name) else { continue }
                for (index, repCount) in reps.enumerated() {
                    let set = SetEntry(
                        weight: weight,
                        reps: repCount,
                        order: order,
                        rpe: index == reps.count - 1 ? 8 : 7.5,
                        completedAt: start.addingTimeInterval(Double(order) * 180 + 300),
                        session: session,
                        exercise: exercise,
                        exerciseNameSnapshot: exercise.name)
                    context.insert(set)
                    order += 1
                }
            }
        }

        let cardio: [(CardioType, TimeInterval, Double, Double)] = [
            (.run, -5 * 3600, 5_200, 330),
            (.walk, -4 * 3600, 2_100, 150),
        ]
        for (type, offset, meters, calories) in cardio {
            let start = now.addingTimeInterval(offset)
            let workout = CardioWorkout(
                type: type,
                start: start,
                end: start.addingTimeInterval(28 * 60),
                distance: meters,
                activeEnergy: calories,
                isLogged: true,
                updatedAt: start,
                originDevice: "screenshot")
            context.insert(workout)
        }
    }
    #endif
}
