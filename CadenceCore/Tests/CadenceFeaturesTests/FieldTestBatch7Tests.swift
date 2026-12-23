import Foundation
import Testing
import CadenceCore

/// Acceptance locks for the 2026-12-06 field-test batch: the phone/Watch
/// completion prompt, Coach says session and PR correctness, the Watch workout
/// chrome/layout, and the Watch main-actor audit. SwiftUI rendering is verified
/// on device; these tests keep the production wiring and pure rules in place.
struct FieldTestBatch7Tests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    @Test func phoneFinalSetOffersAddExerciseOrFinishWorkout() throws {
        let nextUp = try source("Cadence/Cadence/Features/Train/SessionView+NextUp.swift")
        #expect(nextUp.contains("showWorkoutCompletePrompt = true"))
        #expect(nextUp.contains("addExerciseAfterCompletionPrompt()"))

        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains(".sheet(isPresented: $showWorkoutCompletePrompt"))
        let completion = try source("Cadence/Cadence/Features/Train/WorkoutCompleteSheet.swift")
        #expect(completion.contains("workout.complete.done"))
        #expect(completion.contains("Keep going"))
        #expect(!rendering.contains("confirmationDialog(\"End workout?\""))
    }

    @Test func watchFinalSetOffersAddExerciseOrDismiss() throws {
        let view = try watch("WatchStrengthView.swift")
        let alertStart = try #require(view.range(of: ".alert(\"Workout complete\""))
        let alertTail = String(view[alertStart.lowerBound...])
        let messageStart = try #require(alertTail.range(of: "} message:"))
        let alert = String(alertTail[..<messageStart.lowerBound])
        #expect(alert.contains("Button(\"Add exercise\")"))
        #expect(alert.contains("Button(\"Dismiss\", role: .cancel)"))
        #expect(!alert.contains("Button(\"Finish workout\")"))
        #expect(!alert.contains("Button(\"Keep going\""))
        #expect(view.contains("model.goToAddExercise"))
        #expect(!view.contains("Button(\"Cool down, then finish\")"))
    }

    @Test func homeObservationsNeverInventRemainingSessions() {
        let facts = ["Observation — Weekly volume: Bench Press is 4 sets behind target."]

        #expect(CoachSaysComposer.isSpecific(
            "Bench Press is 4 sets behind target.",
            facts: facts, surface: .observations))
        #expect(CoachSaysComposer.isSpecific(
            "Bench Press is 4 sets behind target, with 7 sessions left this week.",
            facts: facts, surface: .observations) == false)
        #expect(CoachSaysComposer.isSpecific(
            "You have 2 training days left this week.",
            facts: facts, surface: .observations) == false)
    }

    @Test func coachSaysSurfacesPRsAndNamesTheExercise() throws {
        let contexts = try source("Cadence/Cadence/Features/Shared/CoachSaysContexts.swift")
        #expect(contexts.contains("TOP HIGHLIGHT"))
        #expect(contexts.contains("personalRecords"))
        #expect(contexts.contains("highlight:"))
        #expect(contexts.contains("Heaviest set"))
        let composer = try source("CadenceCore/Sources/CadenceCore/CoachSays.swift")
        #expect(composer.contains("first sentence must"))
        #expect(composer.contains("name the exercise"))

        let view = try source("Cadence/Cadence/Features/Shared/CoachSaysView.swift")
        #expect(view.contains("context.highlight"))
        #expect(view.contains("coachSays.highlight"))

        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
            + (try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Redesign.swift"))
            + (try source("Cadence/Cadence/Features/Workout/CardioSummaryRedesign.swift"))
        #expect(!summary.contains("CoachSaysView"))
        #expect(!summary.contains("CoachSaysContexts.summary"))
    }

    @Test func watchPlanPageHasExercisesTitleAndScrollsAsOnePage() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains(".watchScreenTitle(\"Exercises\", showsBack: false)"))
        #expect(home.components(separatedBy: "ScrollView {").count - 1 == 1)
        #expect(home.contains("showingRepScheme = true"))
        #expect(home.contains("Text(\"Rep Scheme\")"))
        #expect(!home.contains("Picker(\"Rep Scheme\""))
        #expect(home.contains("Text(repSchemeTitle)"))
    }

    @Test func watchFindExerciseTitleIsAtTheTopAndFocusesOnOpen() throws {
        let add = try watch("WatchAddExercisePicker.swift")
            + (try watch("WatchAddExercisePicker+Entry.swift"))
        #expect(add.contains("embeddedInPager"))
        #expect(add.contains(".watchScreenTitleWithBack(pageTitleText, enabled: true,"))
        #expect(!add.contains("private var pageHeader"))
        #expect(!add.contains("Task.sleep(for: .milliseconds(400))"))
        #expect(add.contains("Task.yield()"))
        #expect(add.contains("isSearchFocused = true"))
    }

    @Test func watchWorkoutPageShowsTimeAndDropsDuplicateTimerAndHR() throws {
        let pages = try watch("WatchStrengthPages.swift")
        let heartStart = try #require(pages.range(of: "struct WatchHeartPage"))
        let controls = String(pages[..<heartStart.lowerBound])
        #expect(controls.contains("private var pageTitle: String"))
        #expect(controls.contains("watchManager.isPaused ? \"Paused\" : \"Summary\""))
        #expect(controls.contains(".watchScreenTitle(pageTitle, showsBack: false)"))
        #expect(controls.contains("WatchStrengthControlsTimePresentation"))
        #expect(!controls.contains("Text(Duration.seconds(watchManager.effectiveElapsed)"))
        #expect(!controls.contains("Label(watchManager.currentBPM"))
        #expect(!controls.contains("ToolbarItem("))
    }

    @Test func watchStatusRowTitlesLiveOnTheClockRowInsteadOfTheLowerNavigationBar() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains(".toolbar(.hidden, for: .navigationBar)"))
        #expect(chrome.contains(".ignoresSafeArea(edges: .top)"))
        #expect(chrome.contains("proxy.safeAreaInsets.top"))
        #expect(chrome.contains("WatchBackButton(action: action)"))
        for name in ["WatchStrengthPages.swift", "WatchStrengthHomeView.swift",
                     "WatchSetKeypadView.swift", "WatchRestView.swift"] {
            let source = try watch(name)
            #expect(source.contains(".watchScreenTitle("), "\(name)")
        }
        #expect(try watch("WatchSetKeypadView.swift")
            .contains("ToolbarItem(placement: .bottomBar)"))
        let add = try watch("WatchAddExercisePicker.swift")
        #expect(!add.contains("WatchPageHeader"))
        #expect(add.contains(".watchScreenTitleWithBack(pageTitleText, enabled: true,"))
    }

    @Test func watchTimerDrivenViewsDoNotInvalidateTheWholePager() throws {
        let cardio = try watch("WatchCardioSessionView.swift")
        #expect(!cardio.contains("TimelineView(.periodic"))
        #expect(cardio.contains("while !Task.isCancelled"))
        let interval = try watch("WatchIntervalView.swift")
        #expect(!interval.contains("TimelineView(.periodic(from: .now, by: 0.5)) {\n                    pager"))
    }

    @Test func watchSummaryCachesTheHeavyPresentation() throws {
        let summary = try watch("WatchStrengthSummaryView.swift")
        #expect(summary.contains("@State private var presentation"))
        #expect(summary.contains("private func makePresentation() async -> WatchWorkoutSummaryPresentation"))
        #expect(summary.contains("Task.detached"))
    }

    @Test func watchHistorySummaryLoadsOffMainAndRestSkipsRedundantWidgetWrites() throws {
        let destination = try watch("WatchWorkoutSummaryViews.swift")
        #expect(destination.contains(".task(id: row.id)"))
        #expect(destination.contains("Task.detached"))
        #expect(!destination.contains("private func strengthSummary("))

        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("guard state != lastWidgetState else { return }"))
    }

    @Test func watchHeartRateSamplesDoNotReconcileInactivityEverySecond() throws {
        let manager = try watch("WatchWorkoutManager.swift")
        #expect(manager.contains("reconcileCardioInactivityIfDue"))
        #expect(!manager.contains("currentBPM = bpm; reconcileWatchStrengthInactivity()"))
    }
}
