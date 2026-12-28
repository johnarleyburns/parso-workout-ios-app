import Foundation
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures

/// Debug-only data for the App Screenshots workflow. Production launches never
/// take this path.
enum WatchScreenshotSupport {
    /// The catalogue walk leaves debug workout fixtures behind; the Today
    /// screen must still render the launcher rows instead of a resume card.
    static var hidesResumableSessionsForCatalog: Bool {
        #if DEBUG
        isCatalogAutoLaunch
        #else
        false
        #endif
    }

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
    /// The `-CadenceWatchScreenshotScreen <SourceViewName>` launch argument
    /// selects one screen from the full-interface capture catalogue.
    static var interfaceScreen: WatchScreenshotScreen? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-CadenceWatchScreenshotScreen"),
              arguments.indices.contains(index + 1) else { return nil }
        return WatchScreenshotScreen(rawValue: arguments[index + 1])
    }

    /// `-CadenceWatchScreenshotCatalog` walks every catalogue screen in one
    /// simulator launch and publishes the current screen name to defaults so
    /// the capture script can screenshot each one without relaunch overhead.
    static var isCatalogAutoLaunch: Bool {
        ProcessInfo.processInfo.arguments.contains("-CadenceWatchScreenshotCatalog")
    }

    static let catalogScreenDefaultsKey = "watch.screenshot.currentScreen"
    static let catalogStateFileName = "watch-screenshot-catalog.txt"

    static var catalogStateURL: URL {
        let fileManager = FileManager.default
        let documents = (try? fileManager.url(for: .documentDirectory, in: .userDomainMask,
                                              appropriateFor: nil, create: true))
            ?? fileManager.temporaryDirectory
        return documents.appendingPathComponent(catalogStateFileName)
    }

    /// Publishes a state marker both in defaults and in a Documents file. The
    /// simulator capture script polls the file so it can screenshot each
    /// catalogue screen only after SwiftUI has mounted it, then acknowledg
    /// before the app advances. This avoids fixed sleeps and splash frames.
    static func publishCatalogState(_ state: String) {
        UserDefaults.standard.set(state, forKey: catalogScreenDefaultsKey)
        try? state.write(to: catalogStateURL, atomically: true, encoding: .utf8)
    }

    static func readCatalogState() -> String? {
        try? String(contentsOf: catalogStateURL, encoding: .utf8)
    }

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
            let now = Date()
            func add(_ title: String, daysAgo: Int, duration: TimeInterval,
                     rows: [(String, Double, Int, Int)]) throws {
                let descriptor = FetchDescriptor<WorkoutSession>(
                    predicate: #Predicate { $0.title == title })
                if (try? context.fetch(descriptor))?.contains(where: {
                    abs($0.date.timeIntervalSince(now.addingTimeInterval(-Double(daysAgo) * 86_400))) < 86_400
                }) == true {
                    return
                }
                let date = Calendar.current.startOfDay(
                    for: now.addingTimeInterval(-Double(daysAgo) * 86_400)).addingTimeInterval(18 * 3600)
                let session = try WorkoutRepository.createSession(title: title, date: date, in: context)
                for row in rows {
                    guard let movement = exercise(row.0) else { continue }
                    for _ in 0..<row.2 {
                        _ = try WorkoutRepository.addSet(to: session, exercise: movement,
                                                         weightKg: row.1, reps: row.3,
                                                         rpe: 8, in: context)
                    }
                }
                session.endedAt = date.addingTimeInterval(duration)
                session.isLogged = true
            }
            try add("Upper Strength", daysAgo: 3, duration: 45 * 60, rows: [
                // Plates without the bar: 185 lb in the US, 80 kg elsewhere.
                ("Bench Press", Locale.current.measurementSystem == .us ? 63.503 : 80 - Exercise.defaultBarWeightKg, 3, 8), ("Barbell Row", 60, 3, 8), ("Barbell Curl", 20, 3, 8),
            ])
            try add("Lower Strength", daysAgo: 5, duration: 50 * 60, rows: [
                ("Back Squat", 80, 4, 8), ("Romanian Deadlift", 60, 4, 8), ("Leg Press", 100, 4, 10),
            ])
            try add("Full Body", daysAgo: 8, duration: 55 * 60, rows: [
                ("Back Squat", 60, 5, 8), ("Bench Press", 60, 5, 8), ("Barbell Row", 50, 5, 8),
            ])
            try context.save()
            defaults.set(true, forKey: marker)
        } catch {
            // Screenshot-only convenience; a failed seed must not affect the app.
        }
    }
    #endif
}
