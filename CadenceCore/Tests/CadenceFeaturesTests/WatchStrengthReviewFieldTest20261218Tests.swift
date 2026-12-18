import Foundation
import Testing

/// Structural guards for the Watch field-test requirements of 2026-12-18:
/// top-level Routines face, Strength routine ordering/review start, compact
/// review rows, routine start, and graphical muscles in exercise detail.
struct WatchStrengthReviewFieldTest20261218Tests {
    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    @Test func routinesIsATopLevelFaceAfterMusclesAndBeforeWorkouts() throws {
        let root = try watch("WatchRootView.swift")
        let today = try #require(root.range(of: "launcherList"))
        let week = try #require(root.range(of: "WatchWeekView("))
        let muscles = try #require(root.range(of: "WatchMuscleCoverageView(summary:"))
        let routines = try #require(root.range(of: "WatchRoutinesLibraryView()"))
        let history = try #require(root.range(of: "WatchMyWorkoutsView("))
        #expect(today.lowerBound < week.lowerBound)
        #expect(week.lowerBound < muscles.lowerBound)
        #expect(muscles.lowerBound < routines.lowerBound)
        #expect(routines.lowerBound < history.lowerBound)
        #expect(root.contains("WatchMyWorkoutsView("))
        #expect(root.contains("isActive: launcherPage == 4"))
        #expect(root.contains(".tag(3)"))
        #expect(root.contains(".tag(4)"))
        #expect(root.contains(".watchPageIndex(current: launcherPage, count: 5)"))
        #expect(root.contains("WatchPagePosition(current: launcherPage, count: 5)"))
        #expect(root.contains("scroll") || root.contains("TabView"))

        let rows = try watch("WatchHomeChoiceRows.swift")
        #expect(!rows.contains("routinesRow"))
        #expect(!rows.contains("watch.workoutChoice.routines"))
        #expect(!rows.contains("destinationKey: \"routines.library\""))
        #expect(!rows.contains("case routines"))

        let library = try watch("WatchRoutinesLibraryView.swift")
        #expect(library.contains(".watchScreenTitle(\"Routines\", showsBack: false)"))
    }

    @Test func myRoutinesAppearsFirstInStrengthRoutines() throws {
        let routines = try watch("WatchStrengthRoutinesView.swift")
        let myRoutines = try #require(routines.range(of: "My routines"))
        let builtIn = try #require(routines.range(of: "ForEach(builtIn)"))
        #expect(myRoutines.lowerBound < builtIn.lowerBound)
        let myID = try #require(routines.range(of: "watchStrength.routines.my"))
        let routineID = try #require(routines.range(of: "watchStrength.routine.\\("))
        #expect(myID.lowerBound < routineID.lowerBound)
    }

    @Test func reviewHasStartAtTopAndSetsUnderMuscle() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        let topStart = try #require(preview.range(of: "startButton(identifier: \"watchStrength.preview.startTop\")"))
        let repScheme = try #require(preview.range(of: "NavigationLink { repDefaults }"))
        #expect(topStart.lowerBound < repScheme.lowerBound)
        #expect(preview.contains("startButton(identifier: \"watchStrength.preview.start\")"))
        let bottomStart = try #require(preview.range(of: "startButton(identifier: \"watchStrength.preview.start\")"))
        let addExercise = try #require(preview.range(of: "Add exercise"))
        #expect(addExercise.lowerBound < bottomStart.lowerBound)

        let rowStart = try #require(preview.range(of: "private func exerciseRow("))
        let rowEnd = try #require(preview.range(of: "private func setCount(",
                                                 range: rowStart.upperBound..<preview.endIndex))
        let row = String(preview[rowStart.lowerBound..<rowEnd.lowerBound])
        let name = try #require(row.range(of: "Text(name.localizedExerciseName)"))
        let muscle = try #require(row.range(of: "Text(detail.primaryMuscleText)"))
        let sets = try #require(row.range(of: "Text(String(localized: \"\\(count) sets\"))"))
        let chevron = try #require(row.range(of: "Image(systemName: \"chevron.right\")"))
        #expect(name.lowerBound < muscle.lowerBound)
        #expect(muscle.lowerBound < sets.lowerBound)
        #expect(sets.lowerBound < chevron.lowerBound)
        // Sets is inside the leading content VStack, not a trailing column.
        let setsToChevron = String(row[sets.upperBound..<chevron.lowerBound])
        #expect(setsToChevron.contains("}\n                .frame(maxWidth: .infinity, alignment: .leading)"))
    }

    @Test func routineOverviewCanStartAndReviewSupportsAutoStart() throws {
        let overview = try watch("WatchRoutineOverviewView.swift")
        let start = try #require(overview.range(of: "watchRoutine.overview.start"))
        let review = try #require(overview.range(of: "watchRoutine.overview.review"))
        #expect(start.lowerBound < review.lowerBound)
        #expect(overview.contains("WatchStrengthPreview(launch: routine.launch, autoStart: true)"))
        #expect(overview.contains("WatchStrengthPreview(launch: routine.launch)"))

        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("var autoStart: Bool = false"))
        #expect(preview.contains("autoStart: Bool = false"))
        #expect(preview.contains("startWorkout()"))
    }

    @Test func exerciseDetailShowsGraphicalMuscleMaps() throws {
        let detail = try watch("WatchExerciseDetailContent.swift")
        #expect(detail.contains("WatchMuscleMapPair("))
        #expect(detail.contains("accessibilityPrefix: \"watchExercise.muscleMap\""))
        #expect(detail.contains("primary: primary"))
        #expect(detail.contains("supporting: supporting"))

        let muscles = try watch("WatchWorkoutMusclesView.swift")
        #expect(muscles.contains("struct WatchMuscleMapPair: View"))
        #expect(muscles.contains("WatchMuscleMapPair(primary: primary, supporting: supporting)"))
        #expect(muscles.contains("MuscleMapLayout.colourLayers"))
    }
}
