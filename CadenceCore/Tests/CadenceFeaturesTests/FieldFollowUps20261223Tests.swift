import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Regression locks for the 2026-12-23 phone/Watch field reports:
/// conditional RPE/RIR, plates, rest next-up, routine detail, intervals,
/// yoga rows, completion sheet, live routine details and partner set sharing.
struct FieldFollowUps20261223Tests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    // MARK: - Settings, Watch sync and conditional effort

    @Test func strengthEffortPreferenceDefaultsOffPersistsAndRemembersMode() {
        let defaults = InMemoryDefaultsStore()
        let initial = AppSettings(storage: defaults)
        #expect(!initial.showStrengthEffort, "RPE/RIR is opt-in, never shown by default")
        #expect(initial.lastStrengthEffortMode == .rir)

        initial.showStrengthEffort = true
        initial.lastStrengthEffortMode = .rpe

        let restored = AppSettings(storage: defaults)
        #expect(restored.showStrengthEffort)
        #expect(restored.lastStrengthEffortMode == .rpe)
    }

    @Test func watchSyncCarriesShowStrengthEffort() {
        let key = WatchSync.Key.showStrengthEffort
        let prefs = WatchSync.Preferences(showStrengthEffort: true)
        let context = WatchSync.Preferences.contextDict(prefs)
        #expect(context[key] as? Bool == true)
        #expect(WatchSync.Preferences().applying(context: context).showStrengthEffort)
        #expect(!WatchSync.Preferences().showStrengthEffort)
        #expect(!WatchSync.Preferences().applying(context: [:]).showStrengthEffort)
    }

    #if canImport(SwiftData)
    @Test func watchStrengthFlowCapturesShowEffortAtWorkoutStart() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let shown = WatchStrengthFlowModel(context: context, showsEffort: true)
        let hidden = WatchStrengthFlowModel(context: context)
        #expect(shown.showsEffort)
        #expect(!hidden.showsEffort, "Watch hides RPE/RIR unless enabled")
    }
    #endif

    // MARK: - Plates and total weight

    @Test func plateStackEditorFixesTheEmptyBarAndAdjustsStandardPlates() {
        let barKg = WorkoutMath.lbToKg(45)
        let empty = PlateStackEditor(unit: .pounds, barWeightKg: barKg, targetTotalDisplay: 45)
        #expect(empty.barDisplay == 45)
        #expect(empty.rawPlateLoadDisplay == 0)
        #expect(empty.totalDisplay == 45)
        #expect(empty.counts.allSatisfy { $0.count == 0 })

        var loaded = PlateStackEditor(unit: .pounds, barWeightKg: barKg, targetTotalDisplay: 135)
        #expect(loaded.counts.map(\.weight) == [Decimal(45), Decimal(35), Decimal(25),
                                                      Decimal(10), Decimal(5),
                                                      Decimal(string: "2.5")!])
        #expect(loaded.perSidePlateList == [45])
        #expect(loaded.totalDisplay == 135)

        let removed = loaded.adjust(weight: 45, by: -1)
        #expect(removed)
        #expect(loaded.rawPlateLoadDisplay == 0)
        #expect(loaded.totalDisplay == 45)
        let restored = loaded.adjust(weight: 45, by: 1)
        #expect(restored)
        let added = loaded.adjust(weight: 10, by: 1)
        #expect(added)
        #expect(loaded.totalDisplay == 155)
        let noChange = loaded.adjust(weight: 45, by: 0)
        #expect(!noChange)
    }

    @Test func strengthFocusDraftDisplaysBarPlusPlateLoad() {
        var draft = StrengthFocusDraft(
            exerciseID: UUID(), editingSetID: nil,
            weight: 0, reps: 5, hasExplicitWeight: true,
            bodyweight: false, nonWeighted: false, performerID: nil,
            setNumber: 1, setTotal: 3, isBarbell: true,
            barWeightKg: 20, effort: nil, effortMode: .rir, unit: .kilograms)
        #expect(draft.weightDisplayText == "0")
        #expect(draft.totalWeightDisplayText == "20", "Empty bar displays the bar weight")
        draft.setWeight(60)
        #expect(draft.totalWeightDisplayText == "80", "Displayed load is bar plus plates")
        draft.setWeight(59.6)
        draft.barWeightKg = 45 / 2.2046226218487757
        #expect(draft.totalWeightDisplayText == "80", "Rounded plates on a 45 lb bar never read 80.01")
    }

    // MARK: - Rest surface, overflow and next-up

    @Test func restShowsUpcomingExerciseAndNoMoreCopy() throws {
        let rest = try source("Cadence/Cadence/Features/Train/StrengthRestSurface.swift")
        #expect(rest.contains("Text(\"Next up:\")"))
        #expect(rest.contains("Text(\"No more exercises planned\")"))
        let card = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        #expect(card.contains("if showsEffort {"),
                "RPE/RIR chips are hidden unless the option is enabled")
        let nextUp = try source("Cadence/Cadence/Features/Train/SessionView+StrengthRestNextUp.swift")
        #expect(nextUp.contains("nextPlannedTarget"))
        #expect(!nextUp.contains("logged.exerciseID"),
                "Next up must use the upcoming planned set, not the completed exercise")
    }

    @Test func overflowOffersShowRPEToggleAndRoutineDetails() throws {
        let options = try source("Cadence/Cadence/Features/Train/StrengthOptionsSheet.swift")
        #expect(options.contains("Show RPE/RIR"))
        #expect(options.contains("strength.options.showEffort"))
        #expect(options.contains("checkRow("))
        #expect(options.contains("Exercise List"))
        #expect(options.contains("strength.options.exerciseList"))
        let sheets = try source("Cadence/Cadence/Features/Train/SessionView+StrengthSheets.swift")
        #expect(sheets.contains("case .toggleShowEffort:"))
        #expect(sheets.contains("settings.showStrengthEffort.toggle()"))
        #expect(sheets.contains("case .routineDetails:"))
        #expect(sheets.contains("liveRoutineDetailsPresented = true"))
        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(layout.contains("showsEffort: settings.showStrengthEffort"))
        #expect(layout.contains("onSelectEffortMode: { mode in setStrengthEffortMode(mode) }"))
    }

    // MARK: - Watch set entry, warm-up and cool-down

    @Test func watchSetEntryLayoutMatchesTheRequestedOrder() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        let bodyStart = try #require(keypad.range(of: "private func bodyContent"))
        let body = String(keypad[bodyStart.lowerBound...])
        let fields = try #require(body.range(of: "fields(card)"))
        let effort = try #require(body.range(of: "if model.showsEffort"))
        let details = try #require(body.range(of: "WatchSetFullWidthRowButton(title: \"Details\""))
        let more = try #require(body.range(of: "WatchSetFullWidthRowButton(title: \"More\""))
        #expect(fields.lowerBound < effort.lowerBound)
        #expect(effort.lowerBound < details.lowerBound)
        #expect(details.lowerBound < more.lowerBound)
        #expect(keypad.contains("WatchSetEffortModeRow("))
        #expect(!keypad.contains("private var moreButton"))
        #expect(!keypad.contains("watchSet.rpe"))
        #expect(keypad.contains("identifier: \"watchSet.details\""))
        #expect(keypad.contains("identifier: \"watchSet.more\""))

        let row = try watch("WatchSetExtraRows.swift")
        #expect(row.contains("WatchSetEffortModeRow"))
        #expect(row.contains("watchSet.rpe"))
        #expect(row.contains("watchSet.rir"))
        #expect(row.contains("WatchSetEntryPresentation.metricFieldMinHeight"))

        let options = try watch("WatchSetOptionsViews.swift")
        #expect(!options.contains("watchSet.exerciseInfo"))
        #expect(options.contains("if showsEffort"))
    }

    @Test func watchWarmUpAndCoolDownUseOneFloatingGreenCheckmark() throws {
        let phase = try watch("WatchPhaseTimerView.swift")
        #expect(phase.contains("WatchSetActionButtonStyle(fill: WatchTone.confirmation, foreground: .black)"))
        #expect(phase.contains("WatchSetEntryPresentation.logButtonSystemImage"))
        #expect(phase.contains(".safeAreaInset(edge: .bottom, spacing: 0)"))
        #expect(!phase.contains("circleButton"))
        #expect(!phase.contains("onPause"))
        #expect(!phase.contains("onAddOneMinute"))

        let warmUp = try watch("WatchWarmUpView.swift")
        #expect(warmUp.contains("model.endWarmup()"))
        #expect(!warmUp.contains("onPause"))
        #expect(!warmUp.contains("add(60)"))

        let coolDown = try watch("WatchCoolDownView.swift")
        #expect(coolDown.contains("endCooldown()"))
        #expect(coolDown.contains("model.skipCooldown()"))
        #expect(coolDown.contains("completeStrengthWorkout(model: model"))
        #expect(!coolDown.contains("confirmationDialog"))
        #expect(!coolDown.contains("onPause"))
        #expect(!coolDown.contains("add(60)"))
    }

    // MARK: - Today, cardio intervals and yoga rows

    @Test func todayHasNoOverflowOrSavedWorkoutsAndUsesEasyOptions() throws {
        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(!header.contains("Menu {"))
        #expect(!header.contains("home.more"))
        #expect(!header.contains("Saved workouts"))
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(!controls.contains("All activities"))
        #expect(!controls.contains("CardioTypePickerView("))
        #expect(!controls.contains("Easy options"))
        #expect(controls.contains("case strength, cardio, yoga, easy"))
        #expect(controls.contains("home.start.easy"))
        #expect(controls.contains("onEasyOptions()"))
        #expect(HomeToolbarPresentation.menu == [.settings])
        let advanced = try source("Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift")
        #expect(!advanced.contains("TemplatesView"))
        #expect(!advanced.contains("Saved Workouts"))
    }

    @Test func intervalsSelectLastUsedAndChangeCommitsFromPickerOrDetails() throws {
        let selection = try source("Cadence/Cadence/Features/Cardio/CardioModeSelectionView.swift")
        #expect(!selection.contains("onChange(of: mode)"))
        #expect(!selection.contains("IntervalSetupView"))
        #expect(selection.contains("IntervalChangePickerView("))
        #expect(selection.contains("interval.select(id)"))
        #expect(selection.contains("settings.lastIntervalProtocolID"))

        let change = try source("Cadence/Cadence/Features/Cardio/IntervalChangeView.swift")
        #expect(change.contains("struct IntervalChangePickerView"))
        #expect(change.contains("struct IntervalChangeDetailView"))
        #expect(change.contains("fullScreenCover(item: $detailOption)"))
        #expect(!change.contains("checkmark.circle.fill"))
        #expect(!change.contains("interval.change.commit"))
        #expect(change.contains("CadencePrimaryButton(title: \"Change\""))
        #expect(!change.contains("CadencePrimaryButton(title: \"Start\""))
        #expect(!change.contains("info.circle"))
        #expect(change.contains("interval.change.detail.back"))
    }

    @Test func yogaRoutineRowsAreTextOnlyWithOneChevron() throws {
        let file = try source("Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift")
        let start = try #require(file.range(of: "struct YogaRoutineSummaryRow"))
        let row = String(file[start.lowerBound...])
        #expect(!row.contains("YogaPhotoView"))
        #expect(!row.contains("plan.media"))
        #expect(!row.contains("chevron.right"))
        #expect(row.contains("Text(verbatim: plan.title)"))
    }

    // MARK: - Routine detail and active exercise instructions

    @Test func routineDetailUsesTextRowsDetailsAndCollapsibleCoverage() throws {
        let detail = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
        #expect(!detail.contains("ExercisePhotoExpansionRow"))
        #expect(!detail.contains("routine.exercise.info."))
        #expect(detail.contains("Show details..."))
        #expect(detail.contains("routine.exercise.showDetails."))
        #expect(detail.contains("routine.exercise.toggle."))
        #expect(!detail.contains("scheduleSection"))
        #expect(!detail.contains("ScheduleWorkoutSection("))
        let coverage = try source("Cadence/Cadence/Features/Library/RoutineDetailView+Coverage.swift")
        #expect(coverage.contains("routine.muscleCoverage.toggle"))
        #expect(coverage.contains("if muscleCoverageExpanded"))
        #expect(coverage.contains("RoutineMuscleCoverageView(coverage: routineCoverage, showsHeader: false)"))
    }

    @Test func phoneActiveExerciseDetailsOpenFromChevronAndDoNotAutoPresentHowTo() throws {
        let flow = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        #expect(!flow.contains("Show details"))
        #expect(flow.contains("strength.set.details"))
        let focus = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocus.swift")
        #expect(!focus.contains("shouldAutoOpen"))
    }

    // MARK: - Completion and live routine details

    @Test func completionSheetKeepsWorkoutOpenUntilDone() throws {
        let sheet = try source("Cadence/Cadence/Features/Train/WorkoutCompleteSheet.swift")
        #expect(sheet.contains("WorkoutCompleteSheet"))
        #expect(sheet.contains("workout.complete.done"))
        #expect(sheet.contains("workout.complete.close"))
        #expect(sheet.contains("Keep going"))

        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains(".sheet(isPresented: $showWorkoutCompletePrompt"))
        #expect(!rendering.contains("confirmationDialog(\"Workout complete\""))
        let completion = try source("Cadence/Cadence/Features/Train/SessionView+WorkoutCompletion.swift")
        #expect(completion.contains("handleWorkoutCompleteSheetDismissed"))
        #expect(completion.contains("endWorkout()"))
        #expect(completion.contains("strengthFocusExerciseID = target"))
        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        let restStart = try #require(layout.range(of: "var strengthFocusBottomBar"))
        let rest = String(layout[restStart.lowerBound...])
        let finishCase = try #require(rest.range(of: "case .finish:"))
        let startCase = try #require(rest.range(of: "case .startSet", range: finishCase.upperBound..<rest.endIndex))
        let finishBlock = String(rest[finishCase.lowerBound..<startCase.lowerBound])
        #expect(finishBlock.contains("showWorkoutCompletePrompt = true"))
    }

    @Test func liveRoutineDetailsPresenterShowsDoneAndRemaining() {
        let set = SessionRenderModel.SetDisplay(
            setID: UUID(), weight: 80, reps: 8, rpe: nil, isWarmup: false,
            kind: .working, usesBodyweight: false, isOwnerSet: true,
            performedBy: nil, isAllTimePR: false)
        let pending = SessionRenderModel.PendingSetDisplay(
            performerID: nil, performerName: "Me", setIndex: 1,
            targetReps: 8, targetWeightKg: 82.5, kind: .working)
        let working = SessionRenderModel.ExerciseContext(
            exerciseID: UUID(), name: "Bench Press", sets: [set],
            pendingCount: 1, pendingReps: [8], performerContexts: [],
            pendingSets: [pending], hasPlannedWork: true)
        let done = SessionRenderModel.ExerciseContext(
            exerciseID: UUID(), name: "Bench Press", sets: [set],
            pendingCount: 0, pendingReps: [], performerContexts: [],
            pendingSets: [], hasPlannedWork: true)
        let rows = LiveRoutineDetailsPresenter.rows(contexts: [working, done], unit: .kilograms)
        #expect(rows.count == 2)
        #expect(rows[0].statusText == "In progress")
        #expect(rows[0].doneText == "80 kg × 8")
        #expect(rows[0].remainingText.contains("1"))
        #expect(rows[1].statusText == "Done")
        #expect(rows[1].remainingText == "No sets left")
    }

    @Test func liveRoutineDetailsOpeningIsWiredFromOverflow() throws {
        let sheets = try source("Cadence/Cadence/Features/Train/SessionView+StrengthSheets.swift")
        #expect(sheets.contains("case .routineDetails:"))
        #expect(sheets.contains("liveRoutineDetailsSheetView"))
        let detail = try source("Cadence/Cadence/Features/Train/StrengthLiveRoutineDetailsSheet.swift")
        #expect(detail.contains("StrengthLiveRoutineDetailsSheet"))
        #expect(detail.contains("strength.routineDetails.sheet"))
        let completion = try source("Cadence/Cadence/Features/Train/SessionView+WorkoutCompletion.swift")
        #expect(completion.contains("LiveRoutineDetailsPresenter.rows"))
    }

    // MARK: - Shared partner plan count

    #if canImport(SwiftData)
    @Test func partnerSharedPlanCountsFiveTotalSetsNotTen() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let partner = try WorkoutRepository.findOrCreatePerson(named: "Alice", in: context)
        let session = try WorkoutRepository.createSession(
            title: "Shared plan", partnerIDs: [partner.id.uuidString], in: context)
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", in: context)
        session.plannedExerciseNames = ["Bench Press"]
        session.plannedPrescriptions = [PlannedExercisePrescription(
            exerciseName: "Bench Press",
            sets: (0..<5).map { _ in
                PlannedSetPrescription(targetReps: 5, targetWeightKg: 100)
            })]
        try context.save()

        let state = SessionRenderModel.build(
            session: session, prRule: .topWeight, formula: .epley,
            allPeople: try WorkoutRepository.allPeople(context),
            plannedExercises: [bench])
        let card = try #require(state.contexts.first)
        #expect(card.pendingSets.count == 5,
                "Five planned sets shared with a partner must not double to ten")
        #expect(Set(card.pendingSets.map(\.performerID)).count == 2,
                "Shared planned rows alternate between both performers")
        let rows = StrengthPlanChecklistPresenter.rows(
            contexts: state.contexts, activeExerciseID: card.exerciseID)
        #expect(rows.first?.status == .current(set: 1, total: 5))
    }

    @Test func sharedPartnerPlanAdvancesAsEitherPerformerLogs() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let partner = try WorkoutRepository.findOrCreatePerson(named: "Alice", in: context)
        let session = try WorkoutRepository.createSession(
            title: "Shared plan", partnerIDs: [partner.id.uuidString], in: context)
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", in: context)
        session.plannedPrescriptions = [PlannedExercisePrescription(
            exerciseName: "Bench Press",
            sets: (0..<5).map { _ in
                PlannedSetPrescription(targetReps: 5, targetWeightKg: 100)
            })]
        _ = try WorkoutRepository.addSet(to: session, exercise: bench,
                                         weightKg: 100, reps: 5, in: context)
        try context.save()

        let state = SessionRenderModel.build(
            session: session, prRule: .topWeight, formula: .epley,
            allPeople: try WorkoutRepository.allPeople(context))
        let card = try #require(state.contexts.first)
        #expect(card.pendingSets.count == 4)
        let rows = StrengthPlanChecklistPresenter.rows(
            contexts: state.contexts, activeExerciseID: nil)
        #expect(rows.first?.status == .planned(total: 5))
    }
    #endif
}
