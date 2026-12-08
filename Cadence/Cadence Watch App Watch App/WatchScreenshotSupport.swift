import Foundation
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures

/// Debug-only data for the App Screenshots workflow. Production launches never
/// take this path.
enum WatchScreenshotSupport {
    static var isScreenshotLaunch: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-CadenceWatchScreenshotSeed")
        #else
        false
        #endif
    }

    /// The rest capture starts a Quick Lift and logs its first set so the real
    /// rest screen (ring, timer, next set) is shown, rather than a mock.
    static var wantsRestScreenshot: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-CadenceWatchScreenshotRest")
        #else
        false
        #endif
    }

    /// Logs the first deterministic set so `WatchRestView` is the real screen
    /// the user sees after a set, not a mock. No-op for other launches,
    /// including every Release build.
    @MainActor
    static func prepareRestScreenshotIfNeeded(_ model: WatchStrengthFlowModel) {
        #if DEBUG
        guard wantsRestScreenshot, case .keypad = model.stage else { return }
        model.currentWeight = 80
        model.currentReps = 8
        _ = model.logSet()
        #endif
    }

    #if DEBUG
    private static let marker = "watch.screenshot.seed.v1"

    @MainActor
    static func seedIfRequested(in context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-CadenceWatchScreenshotSeed") else {
            return
        }
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: marker) else { return }
        do {
            try WorkoutRepository.seedStarterLibraryIfNeeded(context)
            let exercises = try context.fetch(FetchDescriptor<Exercise>())
            func exercise(_ needle: String) -> Exercise? {
                exercises.first { $0.name.caseInsensitiveCompare(needle) == .orderedSame }
                    ?? exercises.first { $0.name.localizedCaseInsensitiveContains(needle) }
            }
            let prior = try WorkoutRepository.createSession(
                title: "Upper Strength",
                date: Date().addingTimeInterval(-86_400),
                in: context)
            if let bench = exercise("Bench Press") {
                _ = try WorkoutRepository.addSet(to: prior, exercise: bench, weightKg: 80,
                                                 reps: 8, rpe: 8, in: context)
            }
            if let row = exercise("Barbell Row") {
                _ = try WorkoutRepository.addSet(to: prior, exercise: row, weightKg: 60,
                                                 reps: 10, rpe: 8, in: context)
            }
            // A completed prior session gives Home useful history without
            // showing the marketing capture an "Unfinished" resume card.
            prior.endedAt = prior.date.addingTimeInterval(45 * 60)
            prior.isLogged = true
            try context.save()
            defaults.set(true, forKey: marker)
        } catch {
            // Screenshot-only convenience; a failed seed must not affect the app.
        }
    }
    #endif
}
