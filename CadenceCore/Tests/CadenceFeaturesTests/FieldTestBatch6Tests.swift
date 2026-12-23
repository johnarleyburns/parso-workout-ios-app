import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Acceptance locks for the 2026-12-05 field-test batch. SwiftUI rendering is
/// verified on device; these tests keep the requested production wiring in place.
struct FieldTestBatch6Tests {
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

    @Test func quickLiftUsesADumbbellOnPhoneAndWatch() {
        #expect(HomeWorkoutStartChoice.strength(.quick).symbol == "dumbbell.fill")
    }

    @Test func coachsLiftIsNotAWorkoutListOption() throws {
        #expect(!HomeWorkoutStartChoice.allChoices.contains(.strength(.suggested)))
        #expect(!HomeWorkoutStartChoice.strengthChoices.contains(.strength(.suggested)))
        let rows = HomeStartList.rows(recentCardio: [])
        #expect(!rows.contains(.choice(.strength(.suggested))))
        let watchHome = try watch("WatchHomeChoiceRows.swift")
        #expect(watchHome.contains("HomeStartList.rows(recentCardio:"))
        #expect(!watchHome.contains("strength(.suggested)"))
    }

    @Test func coachSaysIsGoneFromPlanAndLiveWorkout() throws {
        let planHeader = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
        #expect(!planHeader.contains("CoachSays"))
        let live = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(!live.contains("LiveCoachLine"))
        #expect(!live.contains("CoachSays"))
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(
            "Cadence/Cadence/Features/Shared/CoachSaysContexts.swift").path))
    }

    @Test func editPlanIsGoneFromTheWorkoutOverflow() throws {
        let sheet = try source("Cadence/Cadence/Features/Train/WorkoutOptionsSheet.swift")
        #expect(!sheet.contains("Edit plan"))
        #expect(!sheet.contains("editPlan"))
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(!actions.contains("case .editPlan"))
    }

    @Test func recentExercisesAreOneMenuThatAddsOnSelection() throws {
        let nextUp = try source("Cadence/Cadence/Features/Train/SessionView+AddExercise.swift")
        #expect(nextUp.contains("Text(\"Recent\")"))
        #expect(nextUp.contains("Menu {"))
        #expect(!nextUp.contains("Picker(\"Recent exercise\""))
        #expect(nextUp.contains("session.recentExercise.picker"))
        #expect(!nextUp.contains("session.recentExercise.add"))
        #expect(!nextUp.contains("LazyHGrid"))
    }

    @Test func repSchemeCatalogIncludesOlympicSinglesAndSessionLadders() {
        let ladders = RepSchemePreset.sessionPresets.map(\.ladder)
        #expect(ladders.contains([5, 5, 5]))
        #expect(ladders.contains([8, 8, 8]))
        #expect(ladders.contains([12, 10, 8]))
        #expect(ladders.contains([12, 10, 8, 6]))
        #expect(RepSchemePreset(ladder: Array(repeating: 1, count: 10)).title == "10×1")
        #expect(RepSchemePreset(ladder: Array(repeating: 1, count: 20)).title == "20×1")
        #expect(WorkoutRepScheme.fallback == [8, 8, 8])
    }

    @Test func liveWorkoutRemovesTheRepSchemeSetting() throws {
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(!rendering.contains("SessionRepSchemeSection("))
        #expect(!rendering.contains("currentRepScheme"))
        let options = try source("Cadence/Cadence/Features/Train/WorkoutOptionsSheet.swift")
        #expect(!options.contains("session.repScheme.menu"))
        #expect(!options.contains("Rep scheme:"))
        #expect(options.contains("Workout details"))
    }

    @Test func watchWorkoutFaceCarriesTheRepSchemePicker() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains("watchStrength.repScheme"))
        #expect(home.contains("RepSchemePreset.all"))
    }

    @Test func exerciseRowEndsWithExpandAndKeepsInfoAndChangeToItsLeft() throws {
        let headerSource = try source("Cadence/Cadence/Features/Train/ExerciseCardView+Header.swift")
        let info = try #require(headerSource.range(of: "exercise.info."))
        let change = try #require(headerSource.range(of: "exercise.changeExercise."))
        let expand = try #require(headerSource.range(of: "isExpanded ? \"chevron.up\" : \"chevron.down\""))
        #expect(info.lowerBound < expand.lowerBound)
        #expect(change.lowerBound < expand.lowerBound)
        #expect(!headerSource.contains("ellipsis"),
                "the overflow menu is gone; info and change are direct buttons")
        #expect(!headerSource.contains("confirmationDialog"))
        #expect(!headerSource.contains("Image(systemName: isExpanded ? \"chevron.down\" : \"chevron.right\")"))
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        let header = try #require(card.range(of: "private var setColumnHeader"))
        let actions = try #require(card.range(of: "private var actionButtons"))
        let headerText = String(card[header.lowerBound..<actions.lowerBound])
        #expect(!headerText.contains("onAddSet()"))
    }

    @Test func pendingSetUsesASquareCheckboxAndAdvances() throws {
        let quick = try source("Cadence/Cadence/Features/Train/ExerciseCardView+QuickLog.swift")
        #expect(quick.contains("checkmark.square.fill"))
        #expect(quick.contains(": \"square\""))
        #expect(quick.contains("isGhost || isCurrentPending"))
        let nextUp = try source("Cadence/Cadence/Features/Train/SessionView+NextUp.swift")
        #expect(nextUp.contains("advanceAfterLoggingExercise"))
        #expect(nextUp.contains("showWorkoutCompletePrompt = true"))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains(".sheet(isPresented: $showWorkoutCompletePrompt"))
        let completion = try source("Cadence/Cadence/Features/Train/WorkoutCompleteSheet.swift")
        #expect(completion.contains("WorkoutCompleteSheet"))
        #expect(completion.contains("workout.complete.done"))
        #expect(completion.contains("workout.complete.close"))
    }

    @Test func watchUsesTheSameSchemeDrivenCompletionAndEndPrompt() throws {
        let setCard = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WatchSetCard.swift")
        #expect(setCard.contains("session.plannedRepLadder.map"))
        let model = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WatchStrengthFlowModel.swift")
        #expect(model.contains("currentRepScheme"))
        #expect(model.contains("setRepScheme"))
        #expect(model.contains("allPlannedWorkComplete"))
        #expect(model.contains("allExercisesCompletePrompt = set != nil && allPlannedWorkComplete"))
        let view = try watch("WatchStrengthView.swift")
        let alertStart = try #require(view.range(of: ".alert(\"Workout complete\""))
        let alertTail = String(view[alertStart.lowerBound...])
        let messageStart = try #require(alertTail.range(of: "} message:"))
        let alert = String(alertTail[..<messageStart.lowerBound])
        #expect(alert.contains("Button(\"Add exercise\")"))
        #expect(alert.contains("Button(\"Dismiss\", role: .cancel)"))
        #expect(!alert.contains("Button(\"Finish workout\")"))
        #expect(!alert.contains("Button(\"Keep going\""))
    }

    @Test func watchRestAndSetEntryAreCompact() throws {
        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("Text(\"Saved\")"))
        #expect(rest.contains(".watchBodyBold()"))
        #expect(!rest.contains(".font(.system(.title, design: .rounded)"))
        let components = try watch("WatchKitComponents.swift")
        #expect(components.contains(".padding(.top, 1)"))
        #expect(components.contains(".padding(.bottom, 0)"))
        #expect(WatchSetEntryPresentation.fieldTopSpacing <= 4)
    }

    @Test func watchLeavesTheWallClockToTheSystemStatusBar() throws {
        for name in ["WatchStrengthHomeView.swift", "WatchSetKeypadView.swift",
                     "WatchRestView.swift"] {
            let text = try watch(name)
            #expect(!text.contains("WatchToolbarClock"))
        }
        let pages = try watch("WatchStrengthPages.swift")
        #expect(pages.contains("watchManager.effectiveElapsed"))
        #expect(pages.contains("watchManager.currentBPM"))
    }

    @Test func watchListsUseSmallerTypeAndTighterRows() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains(".watchBodySemibold()"))
        #expect(home.contains(".watchScreenTitle(\"Exercises\", showsBack: false)"))
        #expect(home.contains(".padding(.vertical, 2)"))
        let choices = try watch("WatchHomeStartControls.swift")
            + (try watch("WatchHomeChoiceRows.swift"))
        #expect(choices.contains(".watchBodySemibold()"))
        #expect(choices.contains(".frame(minHeight: 44"))
    }

    @Test func longExerciseNamesGetTwoLinesOnPhone() throws {
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
            + (try source("Cadence/Cadence/Features/Train/ExerciseCardView+Header.swift"))
        #expect(card.contains(".lineLimit(2)"))
        #expect(card.contains(".fixedSize(horizontal: false, vertical: true)"))
        let dock = try source("Cadence/Cadence/Features/Train/SessionView+DockViews.swift")
        #expect(dock.contains("Text(presentation.title)"))
        #expect(dock.contains(".lineLimit(2)"))
        #expect(!dock.contains("Text(presentation.title).font(.headline).lineLimit(1)"))
    }
}
