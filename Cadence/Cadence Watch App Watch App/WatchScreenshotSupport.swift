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
