import Foundation
import SwiftData
import CadenceCore

/// Debug-only data for the reproducible iPad screenshot workflow. Production
/// launches never take this path, and the seeding helpers compile only in Debug.
enum ScreenshotSupport {
    private static let seedMarker = "screenshot.seed.v1"

    /// The first-set teaching card would cover the Recent rail in the live
    /// workout marketing shot; it is a debug-only capture, never a real session.
    static var hidesFirstSetCoachMark: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-CadenceScreenshotNoCoachMark")
        #else
        false
        #endif
    }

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
    /// App Store pictures show a normal week, not five workouts finished today.
    @MainActor
    static func moveSeedBack(in context: ModelContext) {
        let marker = "screenshot.seed.movedBack"
        guard !UserDefaults.standard.bool(forKey: marker) else { return }
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.originDevice == "screenshot" },
            sortBy: [SortDescriptor(\WorkoutSession.date)]))) ?? []
        let cardio = (try? context.fetch(FetchDescriptor<CardioWorkout>(
            predicate: #Predicate { $0.originDevice == "screenshot" }))) ?? []
        for (index, session) in sessions.enumerated() {
            let shift = TimeInterval(sessions.count - index) * 2 * 86_400
            session.date.addTimeInterval(-shift)
            session.endedAt?.addTimeInterval(-shift)
            session.updatedAt = session.date
            for set in session.sets ?? [] { set.completedAt.addTimeInterval(-shift) }
        }
        for workout in cardio {
            workout.start.addTimeInterval(-3 * 86_400)
            workout.end?.addTimeInterval(-3 * 86_400)
            workout.updatedAt = workout.start
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: marker)
    }
    #endif

    /// The section an exercise-detail marketing capture should reveal.
    static var exerciseDetailSection: ExerciseDetailView.ScreenshotSection? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-CadenceScreenshotExerciseMuscles") { return .muscles }
        if arguments.contains("-CadenceScreenshotExerciseHowTo") { return .instructions }
        #endif
        return nil
    }

    /// Resolve a catalog exercise for a debug screenshot route, seeding the
    /// starter library first when a clean simulator has not done so yet.
    @MainActor
    static func screenshotExercise(named name: String, in context: ModelContext) -> Exercise? {
        #if DEBUG
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
        descriptor.fetchLimit = 1
        if let found = (try? context.fetch(descriptor))?.first { return found }
        try? WorkoutRepository.seedStarterLibraryIfNeeded(context)
        return (try? context.fetch(descriptor))?.first
        #else
        return nil
        #endif
    }

    /// A live-looking strength session for the App Store "Strength logging"
    /// screenshot. It is separate from the historical seed so the capture can
    /// show completed + proposed sets without mutating the seeded history.
    /// The screenshot runner launches the app with the target AppleLanguages.
    /// Keep seeded session titles in that language instead of leaking English
    /// workout names into a German App Store shot.
    private static var seedLanguage: String {
        (Locale.preferredLanguages.first ?? "en").lowercased()
    }

    private static var seedStrengthTitle: String {
        if seedLanguage.hasPrefix("de") { return "Oberkörper" }
        if seedLanguage.hasPrefix("zh-hans") { return "上肢力量" }
        if seedLanguage.hasPrefix("zh-hant") { return "上肢力量" }
        if seedLanguage.hasPrefix("es") { return "Tren superior" }
        if seedLanguage.hasPrefix("fr") { return "Haut du corps" }
        if seedLanguage.hasPrefix("nl") { return "Bovenlichaam" }
        if seedLanguage.hasPrefix("pt") { return "Superior" }
        return "Upper Strength"
    }

    private static var seedLowerTitle: String {
        if seedLanguage.hasPrefix("de") { return "Unterkörper" }
        if seedLanguage.hasPrefix("zh-hans") { return "下肢力量" }
        if seedLanguage.hasPrefix("zh-hant") { return "下肢力量" }
        if seedLanguage.hasPrefix("es") { return "Tren inferior" }
        if seedLanguage.hasPrefix("fr") { return "Bas du corps" }
        if seedLanguage.hasPrefix("nl") { return "Onderlichaam" }
        if seedLanguage.hasPrefix("pt") { return "Inferior" }
        return "Lower Strength"
    }

    private static var seedFullBodyTitle: String {
        if seedLanguage.hasPrefix("de") { return "Ganzkörper" }
        if seedLanguage.hasPrefix("zh-hans") { return "全身训练" }
        if seedLanguage.hasPrefix("zh-hant") { return "全身訓練" }
        if seedLanguage.hasPrefix("es") { return "Cuerpo completo" }
        if seedLanguage.hasPrefix("fr") { return "Corps entier" }
        if seedLanguage.hasPrefix("nl") { return "Volledig lichaam" }
        if seedLanguage.hasPrefix("pt") { return "Corpo inteiro" }
        return "Full Body"
    }

    @MainActor
    static func makeScreenshotWorkout(in context: ModelContext) -> WorkoutSession? {
        #if DEBUG
        let stale = (try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.originDevice == "screenshot-live" }))) ?? []
        for session in stale { context.delete(session) }

        let exercises = (try? context.fetch(FetchDescriptor<Exercise>())) ?? []
        func exercise(_ needle: String) -> Exercise? {
            exercises.first { $0.name.caseInsensitiveCompare(needle) == .orderedSame }
                ?? exercises.first { $0.name.localizedCaseInsensitiveContains(needle) }
        }
        guard let bench = exercise("Bench Press"),
              let press = exercise("Overhead Press"),
              let row = exercise("Barbell Row") else { return nil }
        let session = WorkoutSession(title: seedStrengthTitle, date: Date(),
                                     originDevice: "screenshot-live")
        session.plannedExerciseNames = [bench.name, press.name, row.name]
        session.plannedRepLadder = [8, 8, 8]
        context.insert(session)
        let prescriptions = [
            (bench, 80.0, [8, 8, 7]),
            (press, 50.0, [8, 8, 7]),
            (row, 60.0, [10, 10, 9]),
        ]
        session.setPlannedPrescriptionsPreservingExerciseNames(
            prescriptions.map { exercise, weight, reps in
                PlannedExercisePrescription(
                    exerciseName: exercise.name,
                    sets: reps.map { PlannedSetPrescription(targetReps: $0,
                                                            targetWeightKg: weight) })
            })
        try? context.save()
        return session
        #else
        return nil
        #endif
    }

    #if DEBUG
    @MainActor
    private static func seed(_ context: ModelContext) throws {
        let exercises = try context.fetch(FetchDescriptor<Exercise>())
        func exercise(_ needle: String) -> Exercise? {
            exercises.first { $0.name.caseInsensitiveCompare(needle) == .orderedSame }
                ?? exercises.first { $0.name.localizedCaseInsensitiveContains(needle) }
        }

        let now = Date()
        let plans: [(String, TimeInterval, [(String, Double, [Int])])] = [
            (seedStrengthTitle, -3 * 3600, [
                ("Bench Press", 80, [8, 8, 7]),
                ("Overhead Press", 50, [8, 8, 7]),
                ("Barbell Row", 60, [10, 10, 9]),
            ]),
            (seedLowerTitle, -2 * 3600, [
                ("Squat", 110, [6, 6, 6]),
                ("Deadlift", 140, [5, 5]),
                ("Walking Lunge", 20, [12, 12]),
            ]),
            (seedFullBodyTitle, -1 * 3600, [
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

        // Saved Workouts is the current Programs screen. Seed a few reusable
        // days so the App Store capture shows a populated routine list rather
        // than the empty-state copy.
        let templatePlans: [(String, [(name: String, sets: Int, reps: Int)])] = [
            (seedFullBodyTitle, [("Bench Press", 3, 8), ("Back Squat", 3, 5), ("Barbell Row", 3, 8)]),
            (seedStrengthTitle, [("Bench Press", 4, 8), ("Overhead Press", 3, 8), ("Barbell Row", 3, 10)]),
            (seedLowerTitle, [("Back Squat", 5, 5), ("Deadlift", 3, 5), ("Walking Lunge", 3, 12)]),
        ]
        for (name, exercises) in templatePlans {
            let existing = (try? context.fetch(FetchDescriptor<SessionTemplate>(
                predicate: #Predicate { $0.name == name }))) ?? []
            guard existing.isEmpty else { continue }
            try WorkoutRepository.createTemplate(name: name, exercises: exercises, in: context)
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
