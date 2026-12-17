import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Acceptance locks for the 2026-12-17 Watch + phone field-test requirements.
/// SwiftUI rendering is device-verified; these headless tests pin the pure
/// converters and the shipped production wiring.
struct WatchPhoneFieldTestRequirementsTests {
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

    // MARK: - Watch launcher

    @Test func watchStrengthUsesDumbbellAndLauncherDropsCardioAndIntervals() throws {
        let rows = try watch("WatchHomeChoiceRows.swift")
        #expect(rows.contains("case .strength: return \"dumbbell.fill\""))
        #expect(!rows.contains("arrow.left.arrow.right"))
        #expect(!rows.contains("intervals.hiit"))
        #expect(!rows.contains("case .intervals"))
        #expect(!rows.contains("title: \"Intervals\""))
        #expect(!rows.contains("case .intervals:"))
        #expect(rows.contains("HomeStartList.rows(recentCardio:"))
        #expect(rows.contains("WatchAllCardioPicker"))
    }

    @Test func everyWatchCardioEntryOpensTheModeSetup() throws {
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("cardioDestination: { AnyView(cardioSetupView(for: $0)) }"))
        let setup = try watch("WatchCardioSetupView.swift")
        #expect(setup.contains("ForEach(CardioTrainingMode.allCases)"))
        #expect(setup.contains("Steady state"))
        #expect(setup.contains("Intervals"))
        #expect(setup.contains("trainingMode: mode"))
    }

    // MARK: - Strength hub and routines

    @Test func strengthHubOffersRoutinesCoachsPickPreviousAndEmpty() throws {
        let hub = try watch("WatchStrengthHubView.swift")
        #expect(hub.contains("title: \"Routines\""))
        #expect(hub.contains("title: \"Coach's Pick\""))
        #expect(hub.contains("title: \"Previous\""))
        #expect(hub.contains("title: \"Empty\""))
        #expect(hub.contains("WatchStrengthRoutinesView()"))
        #expect(hub.contains("WatchHomeSuggestedStrengthView()"))
        #expect(hub.contains("WatchPreviousListView()"))
        #expect(hub.contains("WatchStrengthView(title: \"Strength\", skipsWarmup: true)"))
        #expect(!hub.contains("\"Quick Lift\""))
        #expect(!hub.contains("title: \"Suggested\""))

        let routines = try watch("WatchStrengthRoutinesView.swift")
        #expect(routines.contains("CustomRoutine"))
        #expect(routines.contains("WatchStrengthRoutines.builtIn()"))
        #expect(routines.contains("routine.decodedPlan()"))
        #expect(routines.contains("Section(\"Custom Routines\")"))
        #expect(routines.contains("Section(\"Built-in\")"))
        #expect(routines.contains("WatchStrengthPreview(launch: routine.launch)"))
    }

    @Test func routinePlansConvertToStrengthLaunchWithPrescriptions() {
        let plan = WorkoutPlan(
            id: "test-routine", name: "Push Day", source: .strengthPreset, scheme: .strength,
            items: [
                PlanItem(id: 0, movement: "Bench Press", reps: 8, targetSets: 3),
                PlanItem(id: 1, movement: "Cable Fly", reps: 12, targetSets: 2),
            ])
        let routine = WatchStrengthRoutines.custom(plan: plan, id: UUID())
        #expect(routine.isCustom)
        #expect(routine.name == "Push Day")
        #expect(routine.exerciseCount == 2)
        #expect(routine.launch.title == "Push Day")
        #expect(routine.launch.exerciseNames == ["Bench Press", "Cable Fly"])
        #expect(routine.launch.planPayload?.strength?.prescriptions.first?.sets.count == 3)
        #expect(routine.launch.planPayload?.strength?.prescriptions.first?.sets.first?.targetReps == 8)

        let builtIn = WatchStrengthRoutines.builtIn(plans: [plan])
        #expect(builtIn.count == 1)
        #expect(!builtIn[0].isCustom)
        #expect(builtIn[0].launch.exerciseNames == ["Bench Press", "Cable Fly"])
    }

    // MARK: - Strength terminology and review list

    @Test func watchSuggestionFlowUsesStrengthTerminology() throws {
        let suggested = try watch("WatchHomeSuggestedStrengthView.swift")
        #expect(suggested.contains(".navigationTitle(\"Strength\")"))
        #expect(suggested.contains("Preparing your Strength workout…"))
        #expect(suggested.contains("create your Strength workout"))
        #expect(!suggested.contains("navigationTitle(\"Lift\")"))
        #expect(!suggested.contains("Preparing your Lift"))
        #expect(!suggested.contains("your Lift"))

        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains(".navigationTitle(\"Strength\")"))
        #expect(preview.contains("This removes the exercise from this Strength plan."))
        #expect(!preview.contains("navigationTitle(\"Lift\")"))
        #expect(!preview.contains("Lift plan"))
    }

    @Test func reviewExerciseRowsHaveChevronsAndLongPressSwapOrDelete() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("Image(systemName: \"chevron.right\")"))
        #expect(!preview.contains("Image(systemName: \"info.circle\")"))
        #expect(preview.contains(".onLongPressGesture(minimumDuration: 0.6)"))
        #expect(preview.contains("Button(\"Swap Exercise\")"))
        #expect(preview.contains("Button(\"Delete Exercise\""))
        #expect(preview.contains("WatchPreviewSwapExerciseView("))
        #expect(preview.contains("private func swapExercise(named name: String, to replacement: String)"))

        let swap = try watch("WatchPreviewSwapExerciseView.swift")
        #expect(swap.contains("WatchAddExercisePicker("))
        #expect(swap.contains("onSwap(entry.name)"))
    }

    // MARK: - Set entry

    @Test func setEntryPinsActionsAndUsesRequestedRowOrder() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(!keypad.contains("WorkoutLayoutPolicy.actionPlacement"))
        #expect(!keypad.contains("remainingBody"))
        let header = try #require(keypad.range(of: "private func header(_ card: WatchSetCardState)"))
        let progress = try #require(keypad.range(of: "private func progressLabel",
                                                  range: header.upperBound..<keypad.endIndex))
        let headerText = String(keypad[header.lowerBound..<progress.lowerBound])
        let progressRow = try #require(headerText.range(of: "progressLabel(card)"))
        let rpe = try #require(headerText.range(of: "watchSet.more"))
        let info = try #require(headerText.range(of: "watchSet.exerciseInfo"))
        let name = try #require(headerText.range(of: "card.exerciseName.localizedExerciseName"))
        #expect(progressRow.lowerBound < rpe.lowerBound)
        #expect(rpe.lowerBound < info.lowerBound)
        #expect(info.lowerBound < name.lowerBound)
        #expect(headerText.contains(".multilineTextAlignment(.center)"))

        let pageStart = try #require(keypad.range(of: "private func page(_ card: WatchSetCardState)"))
        let pageEnd = try #require(keypad.range(of: "private func pinnedColumn",
                                                 range: pageStart.upperBound..<keypad.endIndex))
        let page = String(keypad[pageStart.lowerBound..<pageEnd.lowerBound])
        let scroll = try #require(page.range(of: "ScrollView"))
        let actions = try #require(page.range(of: "actions(card)"))
        #expect(scroll.lowerBound < actions.lowerBound)
        // actions(card) is outside the ScrollView block: the scroll closes before it.
        let between = String(page[scroll.lowerBound..<actions.lowerBound])
        #expect(between.contains("bodyContent(card, isCompact: true)"))
        #expect(between.contains("}"))
    }

    @Test func weightAndRepsShareEqualHalvesOnOneRow() throws {
        let fields = try watch("WatchSetFieldsView.swift")
        #expect(fields.contains("WatchSetFieldsLayout"))
        let labels = try #require(fields.range(of: "if isNonWeighted"))
        let rest = String(fields[labels.lowerBound...])
        let weight = try #require(rest.range(of: "weightField"))
        let reps = try #require(rest.range(of: "repsField"))
        #expect(weight.lowerBound < reps.lowerBound)

        let layout = try watch("WatchRedesignLayout.swift")
        #expect(layout.contains("let halfWidth = usable * 0.5"))
        #expect(layout.contains("let repsWidth = usable - halfWidth"))
        #expect(!layout.contains("0.56"))
        #expect(!layout.contains("0.44"))
    }

    // MARK: - Find Exercise

    @Test func findExerciseOpensDirectSearchWithoutSubmitButtonOrExtraHeader() throws {
        let add = try watch("WatchAddExercisePicker.swift")
            + (try watch("WatchAddExercisePicker+Entry.swift"))
            + (try watch("WatchAddExercisePicker+Results.swift"))
        #expect(!add.contains("findEntryScreen"))
        #expect(!add.contains("hasSubmittedSearch"))
        #expect(!add.contains("Text(\"Search\")"))
        #expect(!add.contains("Button(\"Search\")"))
        #expect(!add.contains("accessibilityIdentifier(\"watchAddExercise.submitSearch\")"))
        #expect(!add.contains("watchAddExercise.matchesHeader"))
        #expect(add.contains("TextField(\"Exercise name\""))
        #expect(add.contains("isSearchFocused = true"))
        #expect(add.contains("Task.yield()"))
        // Find title sits upper left after the back arrow in the compact header.
        let header = try #require(add.range(of: "private var pageHeader"))
        let headerTail = String(add[header.lowerBound...])
        let back = try #require(headerTail.range(of: "WatchHeaderButton(systemImage: \"chevron.left\""))
        let title = try #require(headerTail.range(of: "Text(LocalizedStringKey(mode.pageTitle))"))
        #expect(back.lowerBound < title.lowerBound)
        // The search field and results render directly in the list.
        let picker = try #require(add.range(of: "private var picker: some View"))
        let pickerTail = String(add[picker.lowerBound...])
        #expect(pickerTail.contains("if mode == .find {\n                searchFieldRow\n                searchPhaseContent"))
    }

    // MARK: - Phone launcher

    @Test func phoneHomeTilesAreStrengthRunWalkYogaAndRouteThroughSetup() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        let enumStart = try #require(controls.range(of: "private enum LaunchTile"))
        let enumEnd = try #require(controls.range(of: "private var recentCardio",
                                                 range: enumStart.upperBound..<controls.endIndex))
        let tile = String(controls[enumStart.lowerBound..<enumEnd.lowerBound])
        #expect(tile.contains("case strength, run, walk, yoga"))
        #expect(tile.contains("case .run: return \"Run\""))
        #expect(tile.contains("case .walk: return \"Walk\""))
        #expect(!tile.contains("case .cardio"))
        #expect(!tile.contains("case .intervals"))
        #expect(controls.contains("case .run: onCardio(.run)"))
        #expect(controls.contains("case .walk: onCardio(.walk)"))
        #expect(!controls.contains("onIntervals"))

        // Run/Walk (and other GPS cardios) open CardioGoalSheet, which offers
        // Steady state vs Intervals.
        let start = try source("Cadence/Cadence/Features/Home/HomeView+Start.swift")
        #expect(start.contains("startOutdoorWithGoal(c)"))
        #expect(start.contains("begin(.timer(c))"))
        #expect(start.contains("swimPresented = true"))
        let goal = try source("Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift")
        #expect(goal.contains("CardioModeSelectionView(mode: $mode, interval: $interval)"))
        // Swim, timer cardios, quick-cardio HR gate, and Other Cardio all
        // expose the same mode choice before Start.
        for path in [
            "Cadence/Cadence/Features/Cardio/SwimRecordView.swift",
            "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift",
            "Cadence/Cadence/Features/Shared/PreWorkoutHRView.swift",
            "Cadence/Cadence/Features/Cardio/CardioLogViews.swift",
        ] {
            let surface = try source(path)
            #expect(surface.contains("CardioMode"), "\(path) must offer Steady state / Intervals")
        }
    }

    // MARK: - Custom routines sync

    @Test func customRoutineRoundTripsThroughWatchContext() throws {
        let plan = WorkoutPlan(
            id: "custom-test", name: "Push Day", source: .user, scheme: .strength,
            items: [PlanItem(id: 0, movement: "Bench Press", reps: 8, targetSets: 3)])
        let data = try CustomRoutineCodec.encode(plan)
        let date = Date(timeIntervalSince1970: 42)
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000042")!
        let routine = WatchSync.CustomRoutine(
            id: id, name: "Push Day", exerciseCount: 1, payloadData: data,
            updatedAt: date)
        #expect(WatchSync.CustomRoutine(propertyList: routine.propertyList) == routine)

        let context: [String: Any] = [
            WatchSync.Key.customRoutines: [routine.propertyList],
            WatchSync.Key.contextUpdatedAt: date,
        ]
        let incoming = WatchSync.IncomingContext.from(
            context: context, applyingTo: WatchSync.Preferences())
        #expect(incoming.customRoutines == [routine])

        let handshake = WatchSyncHandshake.Components(context: context)
        let changed = WatchSyncHandshake.Components(context: [
            WatchSync.Key.customRoutines: [],
            WatchSync.Key.contextUpdatedAt: date,
        ])
        #expect(handshake.customExercises != changed.customExercises)
    }

    #if canImport(SwiftData)
    @Test @MainActor func customRoutineStoreUpsertsAndPreservesExistingRows() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        let existingPlan = WorkoutPlan(
            id: "existing", name: "Existing", source: .user, scheme: .strength,
            items: [PlanItem(id: 0, movement: "Squat", reps: 5, targetSets: 3)])
        let existingID = UUID()
        let existing = try CustomRoutineStore.create(existingPlan, id: existingID, in: context)

        let plan = WorkoutPlan(
            id: "incoming", name: "Incoming", source: .user, scheme: .strength,
            items: [PlanItem(id: 0, movement: "Bench Press", reps: 8, targetSets: 3)])
        let incomingID = UUID()
        let row = WatchSync.CustomRoutine(
            id: incomingID, name: "Incoming", exerciseCount: 1,
            payloadData: try CustomRoutineCodec.encode(plan),
            updatedAt: Date(timeIntervalSince1970: 100))
        #expect(try WatchCustomRoutineStore.apply([row], in: context) == 1)
        let stored = try CustomRoutineStore.all(in: context)
        #expect(stored.map(\.id).contains(existing.id))
        #expect(stored.map(\.id).contains(incomingID))
        #expect(try WatchCustomRoutineStore.apply([row], in: context) == 0)
        #expect(try CustomRoutineStore.all(in: context).count == 2)
    }
    #endif
}

