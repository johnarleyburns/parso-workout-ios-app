import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Regression guards for the 2026-12-17 field-test follow-up: Watch Today
/// icons/rows, Strength hub routines, Strength terminology, preview
/// chevrons/long-press delete/swap, set-card header/field/toolbar layout,
/// Find search/results, and phone Home Run/Walk + cardio mode coverage.
struct FieldTest20261217FollowUpTests {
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

    private func addExerciseSource() throws -> String {
        try watch("WatchAddExercisePicker.swift")
            + (try watch("WatchAddExercisePicker+Entry.swift"))
            + (try watch("WatchAddExercisePicker+Results.swift"))
    }

    @Test func watchTodayUsesBarbellAndOffersNoCardioOrIntervalsRows() throws {
        let rows = try watch("WatchHomeChoiceRows.swift")
        #expect(rows.contains("case .strength: return \"dumbbell.fill\""))
        #expect(!rows.contains("arrow.left.arrow.right"))
        #expect(!rows.contains("intervalsRow"))
        #expect(!rows.contains("title: \"Intervals\""))
        #expect(!rows.contains("watch.workoutChoice.intervals"))
        #expect(!rows.contains("destinationKey: \"intervals.hiit\""))
        #expect(rows.contains("HomeStartList.rows(recentCardio:"))
        #expect(rows.contains("case .cardio(let type) = option, type != .hiit"))
        #expect(rows.contains("append(WatchLauncherItem(kind: .choice(option), destinationKey: option.id))"))

        let navigation = try watch("WatchHomeStartControls.swift")
        #expect(navigation.contains("case .cardio(let type):"))
        #expect(navigation.contains("cardioDestination(cardio)"))
        #expect(navigation.contains("case .quickCardio:\n            cardioDestination(.other)"))
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("cardioDestination: { AnyView(cardioSetupView(for: $0)) }"))

        let setup = try watch("WatchCardioSetupView.swift")
            + (try watch("WatchCardioModeViews.swift"))
            + (try watch("WatchCardioSetupView+Page.swift"))
        #expect(setup.contains("WatchCardioModePicker("))
        #expect(setup.contains("Steady state"))
        #expect(setup.contains("Intervals"))
        #expect(setup.contains("trainingMode: mode"))
    }

    @Test func watchStrengthHubHasRoutinesCoachPickPreviousAndEmpty() throws {
        let hub = try watch("WatchStrengthHubView.swift")
        let titles = ["Routines", "Coach's Pick", "Previous", "Empty"].map { "\"\($0)\"" }
        let positions = try titles.map { title -> Int in
            let range = try #require(hub.range(of: "title: \(title)"))
            return hub.distance(from: hub.startIndex, to: range.lowerBound)
        }
        #expect(positions == positions.sorted())
        #expect(hub.contains("WatchStrengthRoutinesView()"))
        #expect(hub.contains("WatchHomeSuggestedStrengthView()"))
        #expect(hub.contains("WatchPreviousListView()"))
        #expect(hub.contains("WatchStrengthView(title: String(localized: \"Strength\"), skipsWarmup: true)"))
        #expect(!hub.contains("\"Quick Lift\""))
        #expect(!hub.contains("title: \"Suggested\""))

        let routines = try watch("WatchStrengthRoutinesView.swift")
        #expect(routines.contains("WatchStrengthRoutines.builtIn()"))
        #expect(routines.contains("WatchRoutineOverviewView(routine: routine)"))
        #expect(routines.contains("My routines"))
        let saved = try watch("WatchRoutinesLibraryView.swift")
        #expect(saved.contains("CustomRoutine"))
        #expect(saved.contains("routine.decodedPlan()"))
        #expect(saved.contains("ForEach(customStrength)"))
        #expect(!saved.contains("Section(\"Custom Routines\")"))
    }

    @Test func watchSuggestedPathUsesStrengthTerminology() throws {
        let suggested = try watch("WatchHomeSuggestedStrengthView.swift")
        #expect(suggested.contains(".watchScreenTitle(\"Coach's Pick\")"))
        #expect(suggested.contains("Preparing your Strength workout…"))
        #expect(suggested.contains("Couldn't create your Strength workout."))
        #expect(!suggested.contains("your Lift"))

        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("navigationTitleText"))
        #expect(preview.contains("\"Strength\""))
        #expect(!preview.contains(".navigationTitle(\"Lift\")"))
        #expect(!preview.contains("Lift plan"))

        let resolver = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WatchSuggestResolver.swift")
        #expect(resolver.contains("No Strength workout"))
        #expect(resolver.contains("Today's Strength workout needs refresh."))
        #expect(resolver.contains("Strength ready, same as iPhone"))
        #expect(!resolver.contains("No Lift"))
        #expect(!resolver.contains("Today's Lift"))
        #expect(!resolver.contains("Lift ready"))

        let sources = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WatchLiftSources.swift")
        #expect(sources.contains("public static let menuTitle = \"Strength\""))
        #expect(sources.contains("case .suggest: \"Strength\""))
        #expect(!sources.contains("case .suggest: \"Lift\""))
    }

    @Test func watchPreviewRowsHaveChevronsAndKeepLongPressDeleteOrSwap() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("exerciseRow(name)"))
        #expect(preview.contains("WatchSuggestedExerciseInfoView(name: infoExercise)"))
        #expect(preview.contains(".sheet(item: $swapTarget)"))
        #expect(preview.contains("confirmationDialog"))
        #expect(!preview.contains("Image(systemName: \"info.circle\").frame(minWidth: 44, minHeight: 44)"))
        #expect(preview.contains("Image(systemName: \"chevron.right\")"))
        #expect(preview.contains("simultaneousGesture(LongPressGesture(minimumDuration: 0.6)"))
        #expect(preview.contains("Button(\"Swap Exercise\")"))
        #expect(preview.contains("Button(\"Delete Exercise\", role: .destructive)"))
        #expect(preview.contains("WatchPreviewSwapExerciseView("))
        #expect(preview.contains("WatchStrengthPreviewExerciseEdits.swapping"))
        let swap = try watch("WatchPreviewSwapExerciseView.swift")
        #expect(swap.contains("WatchAddExercisePicker("))
    }

    @Test func watchPreviewExerciseEditsDeleteAndSwapWithoutMutatingSource() throws {
        let sourcePrescription = PlannedExercisePrescription(
            exerciseName: "Bench Press",
            sets: [
                PlannedSetPrescription(targetReps: 8, targetWeightKg: 60, targetRPE: 8),
                PlannedSetPrescription(targetReps: 8, targetWeightKg: 60),
            ])
        let rowPrescription = PlannedExercisePrescription(
            exerciseName: "Barbell Row",
            sets: [PlannedSetPrescription(targetReps: 10, targetWeightKg: 40)])
        let payload = WatchPlanPayload(strength: .init(
            exerciseNames: ["Bench Press", "Barbell Row"],
            repLadder: [8, 8],
            prescriptions: [sourcePrescription, rowPrescription]))
        let launch = WatchLiftLaunch(title: "Strength",
                                     exerciseNames: ["Bench Press", "Barbell Row"],
                                     repLadder: [8, 8],
                                     planPayload: payload)

        let deleted = WatchStrengthPreviewExerciseEdits.removing(
            "Bench Press", from: launch.exerciseNames, addedPrescriptions: [:])
        #expect(deleted.didChange)
        #expect(deleted.exerciseNames == ["Barbell Row"])

        let swapped = WatchStrengthPreviewExerciseEdits.swapping(
            "Bench Press", with: "Incline Press", launch: launch,
            names: launch.exerciseNames, addedPrescriptions: [:])
        #expect(swapped.didChange)
        #expect(swapped.exerciseNames == ["Incline Press", "Barbell Row"])
        let replacement = swapped.addedPrescriptions["Incline Press"]
        #expect(replacement?.exerciseName == "Incline Press")
        #expect(replacement?.sets.map(\.targetReps) == [8, 8])
        #expect(replacement?.sets.map(\.targetWeightKg) == [nil, nil])
        #expect(replacement?.sets.first?.targetRPE == 8)
        // The source launch is a value and stays untouched.
        #expect(launch.exerciseNames == ["Bench Press", "Barbell Row"])
        #expect(launch.planPayload?.strength?.prescriptions.first?.sets.first?.targetWeightKg == 60)

        let duplicate = WatchStrengthPreviewExerciseEdits.swapping(
            "Bench Press", with: "Barbell Row", launch: launch,
            names: launch.exerciseNames, addedPrescriptions: [:])
        #expect(!duplicate.didChange)
        #expect(duplicate.exerciseNames == launch.exerciseNames)
    }

    @Test func watchSetEntryCounterRPEInfoAndHalfWidthToolbar() throws {
        let set = try watch("WatchSetKeypadView.swift")
        let headerStart = try #require(set.range(of: "private func header(_ card: WatchSetCardState)"))
        let titleRowStart = try #require(set.range(of: "private func titleRow",
                                                   range: headerStart.upperBound..<set.endIndex))
        let header = String(set[headerStart.lowerBound..<titleRowStart.lowerBound])
        #expect(!header.contains("WatchSetProgressLabel(card: card)"))
        #expect(header.contains("titleRow(card)"))
        #expect(header.contains("watchSet.lastTime"))
        #expect(!header.contains("watchSet.rpe"))
        #expect(set.contains(".watchScreenTitle(verbatim: card.exerciseName.localizedExerciseName, showsBack: false)"))
        #expect(set.contains("lifterRow(lifter)"))
        #expect(set.contains("if model.showsEffort"))
        #expect(set.contains("watchSet.details"))
        #expect(set.contains("watchSet.more"))
        #expect(set.contains("ToolbarItem(placement: .bottomBar)"))
        #expect(set.contains("toolbarActions(card)"))
        #expect(!set.contains("actions(card)"))

        let layout = try watch("WatchRedesignLayout.swift")
        #expect(layout.contains("let halfWidth = usable * 0.5"))
        #expect(!layout.contains("0.56"))
        #expect(!layout.contains("stackedFallback"))
        let fields = try watch("WatchSetFieldsView.swift")
        let layoutStart = try #require(fields.range(of: "WatchSetFieldsLayout(spacing:"))
        let layoutFields = String(fields[layoutStart.lowerBound...])
        let weight = try #require(layoutFields.range(of: "weightField"))
        let reps = try #require(layoutFields.range(of: "repsField"))
        #expect(weight.lowerBound < reps.lowerBound)
    }

    @Test func watchFindJumpsToSearchAndResultsAreTightWithFindBackHeader() throws {
        let add = try addExerciseSource()
        #expect(!add.contains("findEntryScreen"))
        #expect(!add.contains("hasSubmittedSearch"))
        #expect(add.contains("TextField(\"Exercise name\""))
        #expect(add.contains("prompt: Text(\"Search\")"))
        #expect(!add.contains("Button(\"Search\")"))
        #expect(!add.contains("watchAddExercise.submitSearch"))
        #expect(!add.contains("Text(\"Filters\")"))
        #expect(!add.contains("watchAddExercise.matchesHeader"))
        #expect(!add.contains("Text(\"Matches\")"))
        #expect(add.contains("isSearchFocused = true"))
        #expect(add.contains("Task.yield()"))
        #expect(add.contains(".watchScreenTitle(verbatim: pageTitleText, showsBack: false)"))
        #expect(!add.contains("private var pageHeader"))
        #expect(add.contains("listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))"))
    }

    @Test func phoneHomeTilesAreStrengthAndCardioWithAllActivitiesSheet() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("case strength, cardio, yoga, easy"))
        #expect(controls.contains("case .strength: return \"Strength\""))
        #expect(controls.contains("case .cardio: return \"Cardio\""))
        #expect(!controls.contains("case strength, routines, run, walk, yoga, cycle"))
        #expect(!controls.contains("return \"Intervals\""))
        #expect(controls.contains("onQuickCardio"))
        #expect(!controls.contains("onIntervals"))
        #expect(controls.contains("case .cardio: onQuickCardio()"))
        #expect(!controls.contains("All activities"))
        #expect(!controls.contains("CardioTypePickerView("))
        #expect(!controls.contains("Text(\"Easy options\")"))
        #expect(controls.contains("case strength, cardio, yoga, easy"))
        #expect(controls.contains("home.start.easy"))
        #expect(!controls.contains("case .run: onCardio(.run)"))
        #expect(!controls.contains("case .walk: onCardio(.walk)"))

        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(dashboard.contains("onCardio: { start($0) }"))
        #expect(dashboard.contains("HomeWorkoutStartControls("))
        #expect(!dashboard.contains("intervalType = .hiit"))

        let start = try source("Cadence/Cadence/Features/Home/HomeView+Start.swift")
        #expect(start.contains("startOutdoorWithGoal(c)"))
        let cardioStart = try source("Cadence/Cadence/Features/Home/HomeView+CardioStart.swift")
        #expect(cardioStart.contains("func startOutdoorWithGoal"))
        #expect(cardioStart.contains("cardioGoalFor = type"))
        let goal = try source("Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift")
        #expect(goal.contains("CardioModeSelectionView"))
        #expect(goal.contains("mode == .intervals"))
        #expect(goal.contains("interval.protocolID"))
        #expect(CardioTrainingMode.allCases.map(\.title) == ["Steady state", "Intervals"])

        // Scheduling a boxing/cardio session must also land on a setup surface
        // with the same Steady State / Intervals choice; only legacy HIIT skips it.
        let calendarPicker = try source("Cadence/Cadence/Features/Calendar/CalendarCardioPickerView.swift")
        #expect(!calendarPicker.contains("type == .hiit || type == .boxing"))
        #expect(calendarPicker.contains("CardioGoalSheet("))
        #expect(calendarPicker.contains("TimerCardioSetupView("))
        let calendarTimer = try source("Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift")
        #expect(calendarTimer.contains("CardioModeCompactPicker"))
    }
}
