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
        #expect(rendering.contains("confirmationDialog(\"Workout complete\""))
        #expect(rendering.contains("Button(\"Add exercise\")"))
        #expect(rendering.contains("Button(\"Finish workout\")"))
        #expect(!rendering.contains("confirmationDialog(\"End workout?\""))
    }

    @Test func watchFinalSetOffersAddExerciseOrFinishWorkout() throws {
        let view = try watch("WatchStrengthView.swift")
        #expect(view.contains("Button(\"Add exercise\")"))
        #expect(view.contains("Button(\"Finish workout\")"))
        #expect(view.contains("model.goToAddExercise"))
        #expect(!view.contains("Button(\"Cool down, then finish\")"))
    }

    @Test func sessionsRemainingFactIncludesTodayAndZeroIsRejected() {
        let fact = CoachSaysComposer.sessionsRemainingFact(plannedRemaining: 1,
                                                           includesToday: true)
        #expect(fact.lowercased().contains("today is included"))
        #expect(fact.contains("1"))
        let facts = ["Training days left this week: 1.", fact,
                     "Today's planned workout: Upper Body."]

        #expect(CoachSaysComposer.isSpecific(
            "You have 0 sessions left this week.",
            facts: facts, surface: .week) == false)
        #expect(CoachSaysComposer.isSpecific(
            "You have 1 session left this week, and today is included.",
            facts: facts, surface: .week))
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
        #expect(summary.contains("CoachSaysContexts.summary"))
    }

    @Test func watchPlanPageHasExercisesTitleAndScrollsAsOnePage() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains("WatchPageHeader(title: \"Exercises\")"))
        #expect(home.components(separatedBy: "ScrollView {").count - 1 == 1)
        #expect(home.contains("showingRepScheme = true"))
        #expect(home.contains("Text(\"Rep Scheme\")"))
        #expect(!home.contains("Picker(\"Rep Scheme\""))
        #expect(home.contains("Text(repSchemeTitle)"))
        #expect(home.contains("minHeight: 28"))
    }

    @Test func watchFindExerciseTitleIsAtTheTopAndFocusesOnOpen() throws {
        let add = try watch("WatchAddExercisePicker.swift")
            + (try watch("WatchAddExercisePicker+Entry.swift"))
        #expect(add.contains("embeddedInPager"))
        #expect(add.contains("WatchPageHeader(title: LocalizedStringKey(mode.pageTitle))"))
        #expect(add.contains("Task.sleep(for: .milliseconds(400))"))
        #expect(add.contains("isSearchFocused = true"))
    }

    @Test func watchWorkoutPageCentersWorkoutAndDropsTimerAndHR() throws {
        let pages = try watch("WatchStrengthPages.swift")
        let controlsEnd = try #require(pages.range(of: "private func computeLiveSummary"))
        let controls = String(pages[..<controlsEnd.lowerBound])
        #expect(controls.contains("WatchPageHeader(title: \"Workout\")"))
        #expect(!controls.contains("Text(Duration.seconds(watchManager.effectiveElapsed)"))
        #expect(!controls.contains("Label(watchManager.currentBPM"))
        #expect(!controls.contains("ToolbarItem("))
    }

    @Test func watchPagerKeepsOneStableTopChrome() throws {
        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains(".toolbar(.hidden, for: .navigationBar)"))
        for name in ["WatchStrengthPages.swift", "WatchStrengthHomeView.swift",
                     "WatchSetKeypadView.swift", "WatchRestView.swift"] {
            let source = try watch(name)
            for placement in [".topBarLeading", ".topBarTrailing", ".bottomBar"] {
                #expect(!source.contains("ToolbarItem(placement: \(placement)"), "\(name) \(placement)")
            }
        }
        #expect(try watch("WatchAddExercisePicker.swift").contains("WatchPageHeader"))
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
        #expect(summary.contains("private func makePresentation()"))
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
