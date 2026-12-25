import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Regression locks for the 2026-12-23 phone field report. Each requirement in
/// `docs/requirements/phone-field-test-2026-12-23.md` has behavioral coverage
/// and where appropriate a structural UI guard.
struct PhoneFieldTest20261223Tests {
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

    private func exists(_ relativePath: String) -> Bool {
        FileManager.default.fileExists(atPath: root().appendingPathComponent(relativePath).path)
    }

    private func allSwiftFiles(under relativePath: String) throws -> [(String, String)] {
        let base = root().appendingPathComponent(relativePath)
        let enumerator = FileManager.default.enumerator(at: base,
            includingPropertiesForKeys: nil)!
        var result: [(String, String)] = []
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let relative = url.path.replacingOccurrences(of: root().path + "/", with: "")
            result.append((relative, try String(contentsOf: url, encoding: .utf8)))
        }
        return result
    }

    // MARK: - Today: greeting, Easy yoga, 2x2 launcher, recommendation

    @Test func todayTitleUsesLocalTimeGreetingBuckets() {
        let expected: [(Int, TodayGreeting)] = [
            (0, .goodNight), (4, .goodNight), (5, .goodMorning), (11, .goodMorning),
            (12, .goodDay), (13, .goodDay), (14, .goodAfternoon), (16, .goodAfternoon),
            (17, .goodEvening), (20, .goodEvening), (21, .goodNight), (23, .goodNight)
        ]
        var seen: Set<TodayGreeting> = []
        for (hour, greeting) in expected {
            #expect(TodayGreeting(hour: hour) == greeting)
            seen.insert(greeting)
        }
        #expect(seen == Set(TodayGreeting.allCases))
    }

    @Test func todayHeaderRendersGreetingInsteadOfStaticTodayTitle() throws {
        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(header.contains("TodayGreeting(date: context.date)"))
        #expect(!header.contains("Text(\"Today\")"))
    }

    @Test func easyOptionsIncludesEasyYogaAndNoChooseAnyWorkout() throws {
        let view = try source("Cadence/Cadence/Features/Home/RecoveryOptionsView.swift")
        #expect(view.contains("Easy yoga"))
        #expect(view.contains("onYoga"))
        #expect(!view.contains("Choose any workout"))
        #expect(!view.contains("onChooseWorkout"))
        #expect(RecoveryOptionsPresenter.easyYogaID == "recovery.easy.yoga")
        #expect(RecoveryOptionsPresenter.easyYogaTitle == "Easy yoga")
    }

    @Test func todayStartGridIsTwoByTwoWithEasyTileAndNoHeaderLink() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("case strength, cardio, yoga, easy"))
        #expect(controls.contains("case .easy: return \"Easy\""))
        #expect(controls.contains("case .easy: onEasyOptions()"))
        #expect(controls.contains("home.start.easy"))
        #expect(!controls.contains("Easy options"))
        #expect(!controls.contains("home.start.easyOptions"))
        #expect(controls.contains("return 2"))
        #expect(controls.contains("LayoutMetrics.startTileHeight"))
    }

    @Test func recommendedStrengthStartsDirectlyWithoutPlannedPreview() throws {
        let routing = try source("Cadence/Cadence/Features/Home/HomeRouting.swift")
        #expect(!routing.contains("PlannedWorkoutDetailView"))
        #expect(!routing.contains("plannedWorkoutDetail"))
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(!content.contains("plannedWorkoutDetail"))
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("handleEditorStart(plan)"))
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(scroll.contains("homeTodayScheduleOrRecommendationContent"))
        let card = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        #expect(card.contains("onStart()"))
        #expect(card.contains("home.recommendedForYou.detail.start"))
    }

    // MARK: - Cardio setup and intervals

    @Test func cardioSetupMovesSecondaryControlsIntoOptionsAndStartToBottom() throws {
        for path in [
            "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift",
            "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift"
        ] {
            let view = try source(path)
            #expect(view.contains("isPlain: true"))
            #expect(view.contains("showsAction: false"))
            #expect(view.contains("safeAreaInset(edge: .bottom, spacing: 0)"))
            #expect(!view.contains("showsAction: !scheduleOnly"))
            let body = try #require(view.range(of: "var body: some View"))
            let setupEnd = try #require(view.range(of: "private var rowsCard", range: body.upperBound..<view.endIndex))
            let mainSurface = String(view[body.upperBound..<setupEnd.lowerBound])
            #expect(!mainSurface.contains("rowsCard"))
            #expect(mainSurface.contains("CardioMode"))
        }
        let goal = try source("Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift")
        let optionsStart = try #require(goal.range(of: "private var optionsSheet"))
        #expect(goal[optionsStart.lowerBound...].contains("rowsCard"))
        let timer = try source("Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift")
        let timerOptionsStart = try #require(timer.range(of: "private var optionsSheet"))
        #expect(timer[timerOptionsStart.lowerBound...].contains("rowsCard"))
    }

    @Test func intervalListHasNoCheckmarksOrFooterAndDetailChangeSelects() throws {
        let view = try source("Cadence/Cadence/Features/Cardio/IntervalChangeView.swift")
        #expect(!view.contains("checkmark.circle.fill"))
        #expect(!view.contains("interval.change.commit"))
        #expect(!view.contains("checkedID"))
        #expect(view.contains("interval.change.row."))
        #expect(view.contains("fullScreenCover(item: $detailOption)"))
        #expect(view.contains("interval.change.detail.commit"))
        #expect(view.contains("CadencePrimaryButton(title: \"Change\""))
    }

    @Test func activeIntervalSkipIsImmediateAndCooldownNextOmitsTimer() throws {
        let interval = try source("Cadence/Cadence/Features/Intervals/IntervalView.swift")
        #expect(!interval.contains("showSkipConfirmation"))
        #expect(!interval.contains("Skip this phase?"))
        #expect(interval.contains("Button(\"Skip phase\") { skipPhase() }"))
        let leaves = try source("Cadence/Cadence/Features/Intervals/IntervalLiveLeaves.swift")
        #expect(leaves.contains("next.phase.kind != .cooldown"))
        #expect(leaves.contains("String(localized: \"Cool Down\")"))
    }

    // MARK: - TD3 and phone Workout Plan requirements

    @Test func td3CoachSaysIsRemovedEverywhereAndReadmeExplainsWhy() throws {
        for path in [
            "Cadence/Cadence/Features/Shared/CoachSaysView.swift",
            "Cadence/Cadence/Features/Shared/CoachSaysGenerator.swift",
            "Cadence/Cadence/Features/Shared/CoachSaysContexts.swift",
            "Cadence/Cadence/Features/Shared/TypewriterText.swift",
            "Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift",
            "Cadence/Cadence/Features/Shared/LiveCoachLine.swift",
            "CadenceCore/Sources/CadenceCore/CoachSays.swift",
            "CadenceCore/Sources/CadenceCore/LiveInsight.swift",
        ] {
            #expect(!exists(path), "removed Coach Says file still exists: \(path)")
        }
        let settings = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(!settings.contains("coachSaysEnabled"))
        #expect(!settings.contains("Coach says"))
        let appSettings = try source("CadenceCore/Sources/CadenceWorkoutFeatures/AppSettings.swift")
        #expect(!appSettings.contains("coachSaysEnabled"))
        let export = try source("CadenceCore/Sources/CadenceCore/DataExport.swift")
        #expect(!export.contains("coachSaysEnabled"))
        let view = try source("Cadence/Cadence/Features/Home/WhyWorkoutView.swift")
        #expect(!view.contains("coachSaysEnabled"))
        let readme = try source("README.md")
        #expect(readme.contains("Coach Says (LLM) removed"))
        #expect(readme.contains("extremely small model size and context window"))
        for file in try allSwiftFiles(under: "Cadence/Cadence") where !file.0.contains("Localizable") {
            #expect(!file.1.contains("CoachSaysView("), "\(file.0) still renders Coach Says")
        }
    }

    @Test func wp1ExerciseRowsAreTextOnlyAndExpandedHasDetailsButton() throws {
        let row = try source("Cadence/Cadence/Features/Home/CompactExerciseRow.swift")
        #expect(!row.contains("ExerciseThumbnail("))
        #expect(!row.contains("exerciseInfo"))
        #expect(!row.contains("Menu {"))
        #expect(!row.contains("ellipsis"))
        #expect(row.contains("Text(\"Details\")"))
        #expect(row.contains("editor.exerciseDetails."))
        #expect(row.contains("if let onInfo"))
        #expect(row.contains("if let onRemove"))
        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(editing.contains("onInfo: { detailExercise = exerciseIndex[exercise.name.lowercased()] }"))
        #expect(editing.contains("CompactExerciseRow("))
    }

    @Test func wp2WorkoutPlanDetailsHasSingleBottomSwapAction() throws {
        let overflow = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Overflow.swift")
        let sheetEnd = try #require(overflow.range(of: "struct PlanEquipmentRestrictionPresentation"))
        let sheet = String(overflow[overflow.startIndex..<sheetEnd.lowerBound])
        let detailStart = try #require(sheet.range(of: "func planExerciseDetailSheet"))
        let detail = String(sheet[detailStart.lowerBound...])
        #expect(detail.contains("ExerciseDetailView("))
        #expect(detail.contains("actionTitle: String(localized: \"Swap\")"))
        #expect(detail.contains("onAddToWorkout:"))
        #expect(detail.contains("exercisePickerIntent = .swap(rowID)"))
        #expect(detail.components(separatedBy: "actionTitle:").count - 1 == 1)
    }

    @Test func wp3SwapNeverCommitsOnRowTapAndConfirmsThroughDetail() throws {
        let swap = try source("Cadence/Cadence/Features/Train/ExerciseSwapView.swift")
        #expect(!swap.contains("ExerciseThumbnail("))
        #expect(swap.contains("@State private var pendingPick: Exercise?"))
        #expect(swap.contains("Button { preview(result) } label: { row(result) }"))
        #expect(swap.contains(".sheet(item: $pendingPick)"))
        #expect(swap.contains("actionTitle: String(localized: \"Swap\")"))
        #expect(swap.contains("onAddToWorkout:"))
        #expect(swap.contains("pendingPick = nil"))
        #expect(swap.contains("commit(exercise)"))
        #expect(swap.components(separatedBy: "onPick(exercise)").count - 1 == 1)
        #expect(!swap.contains("private func pick("))
    }

    @Test func wp4SwapSearchRowsDropImagesAndDetailOffersSwap() throws {
        let controls = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Controls.swift")
        let swapStart = try #require(controls.range(of: "if action == .swap"))
        let swapRow = String(controls[swapStart.lowerBound...])
        #expect(swapRow.contains("Text(\"Details\")"))
        #expect(swapRow.contains("picker.swapDetails."))
        #expect(swapRow.contains("ExerciseDetailRoute.exercise(ex.id)"))
        #expect(!swapRow.contains("ExerciseThumbnail("))
        let equipment = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift")
        #expect(equipment.contains("!photoEntries.isEmpty, action != .swap"))
        let routes = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Routes.swift")
        #expect(routes.contains("actionTitle: action.detailActionTitle"))
    }

    @Test func wp5WorkoutPlanNoLongerEmbedsScheduleThisWorkout() throws {
        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        #expect(!editor.contains("planScheduleSection"))
        #expect(!editor.contains("ScheduleWorkoutSection"))
        let schedule = try source("Cadence/Cadence/Features/Calendar/ScheduleWorkoutSection.swift")
        #expect(schedule.contains("Schedule this workout"))
    }

    @Test func wp6VolumeSummaryShowsSimplePlannedCountsOnly() throws {
        let volume = try source("Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift")
        #expect(volume.contains("Planned \\(plannedExerciseCount) exercises totalling \\(plannedSetCount) sets"))
        #expect(volume.contains("if presentation != .planned"))
        #expect(volume.contains("var plannedExerciseCount: Int = 0"))
        #expect(volume.contains("var plannedSetCount: Int = 0"))
        #expect(!volume.contains("current) / \\(planned) \\(String(localized: \"sets\"))"))
        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        #expect(editor.contains("plannedExerciseCount: plannedExerciseCount"))
        #expect(editor.contains("plannedSetCount: plannedSetCount"))
        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(editing.contains("var plannedExerciseCount: Int { plan.exercises.count }"))
        #expect(editing.contains("var plannedSetCount: Int"))
    }

    @Test func wp7ExerciseRowsSwipeDeleteAndAddExerciseLivesInOverflow() throws {
        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        #expect(!editor.contains("accessibilityIdentifier(\"editor.addExercise\")"))
        #expect(!editor.contains("Image(systemName: \"plus\")"))
        let overflow = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Overflow.swift")
        #expect(overflow.contains("Label(\"Add Exercise\", systemImage: \"plus\")"))
        #expect(overflow.contains("accessibilityIdentifier(\"editor.addExercise\")"))
        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(editing.contains(".swipeToDelete(accessibilityLabel: String(localized: \"Remove exercise\"))"))
        #expect(editing.contains("func removePlanExercise("))
    }

    // MARK: - SE1–SE12 active strength, add exercise and summary

    @Test func se1WarmUpRemovesExtraControlsAndUsesAppColors() throws {
        let overlay = try source("Cadence/Cadence/Features/Shared/GuidedPhaseOverlay.swift")
        #expect(!overlay.contains("addMinute"))
        #expect(!overlay.contains("onAddOneMinute"))
        #expect(!overlay.contains("+1 min"))
        #expect(!overlay.contains("Image(systemName: \"plus\")"))
        #expect(!overlay.contains("pause.fill"))
        #expect(!overlay.contains("play.fill"))
        #expect(overlay.contains("tint == .orange ? CadenceTheme.success : tint"))
        #expect(overlay.contains("CadenceMetricText(text: clock)"))
        #expect(overlay.contains(".foregroundStyle(CadenceTheme.textPrimary)"))
        #expect(overlay.contains("Text(\"Skip\")") || overlay.contains("finishTitle"))
        let cardioPhases = try source("Cadence/Cadence/Features/Cardio/CardioLiveRedesignViews.swift")
        #expect(cardioPhases.contains("phase == .warmup ? CadenceTheme.success : CadenceTheme.cardio"))
    }

    @Test func se2SetEntryChevronOpensFullExerciseDetails() throws {
        let view = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        let start = try #require(view.range(of: "Text(verbatim: setProgressText)"))
        let end = try #require(view.range(of: "strength.set.details", range: start.upperBound..<view.endIndex))
        let row = String(view[start.lowerBound..<end.upperBound])
        #expect(row.contains("if let mainMuscle"))
        #expect(row.contains("onOpenDetails()"))
        #expect(row.contains("chevron.right"))
        #expect(!view.contains("Show details"))
        #expect(!view.contains("Hide details"))
        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(layout.contains("onOpenDetails: { starRestNextExerciseDetail(exercise) }"))
    }

    @Test func se3OverflowAndLiveSheetUseExerciseListTerminology() throws {
        let options = try source("Cadence/Cadence/Features/Train/StrengthOptionsSheet.swift")
        #expect(options.contains("optionRow(\"Exercise List\""))
        #expect(options.contains("strength.options.exerciseList"))
        #expect(!options.contains("Routine details"))
        let completion = try source("Cadence/Cadence/Features/Train/SessionView+WorkoutCompletion.swift")
        #expect(completion.contains("title: String(localized: \"Exercise List\")"))
        #expect(options.contains("onSelect(.routineDetails)"))
    }

    @Test func se4OverflowOffersRepSchemeAndSheetChangesIt() throws {
        let options = try source("Cadence/Cadence/Features/Train/StrengthOptionsSheet.swift")
        #expect(options.contains("valueRow(\"Rep Scheme\""))
        #expect(options.contains("strength.options.repScheme"))
        #expect(options.contains("onSelect(.repScheme)"))
        #expect(options.contains("case repScheme"))
        let sheets = try source("Cadence/Cadence/Features/Train/SessionView+StrengthSheets.swift")
        #expect(sheets.contains("case .repScheme:"))
        #expect(sheets.contains("RepSchemeSheet(current: currentRepScheme)"))
        #expect(sheets.contains("setRepScheme(reps)"))
        let session = try source("Cadence/Cadence/Features/Train/SessionView.swift")
        #expect(session.contains("@State var strengthRepSchemePresented = false"))
        #expect(session.contains("@State var restNextExerciseDetail: Exercise?"))
    }

    @Test func se5AddedExerciseRespectsCurrentRepSchemeSetCount() throws {
        #expect(WorkoutRepScheme.isValid([8, 8, 8]))
        #expect(!WorkoutRepScheme.isValid([]))
        let suggest = try source("Cadence/Cadence/Features/Train/SessionView+SuggestExercise.swift")
        #expect(suggest.contains("WorkoutRepScheme.used(by: session)"))
        #expect(suggest.contains("sets = scheme.map { PlannedSetPrescription(targetReps: $0,"))
        #expect(suggest.contains("suggestion.plannedSets"))
    }

    @Test func se6RestNextUpHasChevronDetailAndSwap() throws {
        let rest = try source("Cadence/Cadence/Features/Train/StrengthRestSurface.swift")
        #expect(!rest.contains("ExerciseThumbnail("))
        #expect(rest.contains("Button(action: onOpenNextExercise)"))
        #expect(rest.contains("Image(systemName: \"chevron.right\")"))
        #expect(rest.contains("rest.nextUp.open"))
        let focus = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(focus.contains("starRestNextExerciseDetail(next)"))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains(".sheet(item: $restNextExerciseDetail)"))
        #expect(rendering.contains("actionTitle: String(localized: \"Swap\")"))
    }

    @Test func se7NoMoreExercisesPlannedOffersAddExercise() throws {
        let rest = try source("Cadence/Cadence/Features/Train/StrengthRestSurface.swift")
        let noneStart = try #require(rest.range(of: "Text(\"No more exercises planned\")"))
        let noneTail = String(rest[noneStart.lowerBound...].prefix(700))
        #expect(noneTail.contains("CadenceActionButton(title: String(localized: \"Add Exercise\")"))
        #expect(noneTail.contains("onAddExercise()"))
        #expect(noneTail.contains("rest.nextUp.addExercise"))
        let focus = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(focus.contains("onAddExercise: { presentStrengthAdd() }"))
    }

    @Test func se8AddExercisePresentsImmediatelyWhileRequestLoads() throws {
        let sheets = try source("Cadence/Cadence/Features/Train/SessionView+StrengthSheets.swift")
        let start = try #require(sheets.range(of: "func presentStrengthAdd"))
        let end = try #require(sheets.range(of: "var strengthOptionsSheetView", range: start.upperBound..<sheets.endIndex))
        let present = String(sheets[start.lowerBound..<end.lowerBound])
        let show = try #require(present.range(of: "strengthAddPresented = true"))
        let task = try #require(present.range(of: "Task { @MainActor in"))
        #expect(show.lowerBound < task.lowerBound)
        #expect(present.contains("strengthAddRequest = nil"))
        #expect(!sheets.contains("if let request = strengthAddRequest"))
        let sheet = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift")
        #expect(sheet.contains("let request: SuggestedExerciseRequest?"))
        #expect(sheet.contains("@State private var calculating = true"))
        #expect(sheet.contains(".task(id: request?.id)"))
    }

    @Test func se9AddExerciseRowsHaveNoImagesAndDetailAdds() throws {
        let rows = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet+Rows.swift")
        #expect(!rows.contains("ExerciseThumbnail("))
        #expect(!rows.contains("Image(systemName: \"plus\")"))
        #expect(rows.contains("Image(systemName: \"chevron.right\")"))
        let sheet = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift")
        #expect(sheet.contains("preview = .exercise(exercise)"))
        #expect(sheet.contains(".sheet(isPresented: Binding(get: { preview != nil }"))
        #expect(sheet.contains("actionTitle: String(localized: \"Add Exercise\")"))
        #expect(sheet.contains("case .exercise(let exercise): onAddExercise(exercise)"))
        #expect(sheet.contains("case .suggested(let suggestion, _): onAddSuggested(suggestion)"))
        #expect(sheet.contains("dismiss()"))
        #expect(!sheet.contains("private func thumbnail("))
    }

    @Test func se10BestFitIsOneRowWithAChevronThatOpensDetail() throws {
        let sheet = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift")
        let rows = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet+Rows.swift")
        let bestStart = try #require(rows.range(of: "func bestFitCard"))
        let bestEnd = try #require(rows.range(of: "func addRow", range: bestStart.upperBound..<rows.endIndex))
        let best = String(rows[bestStart.lowerBound..<bestEnd.lowerBound])
        #expect(best.components(separatedBy: "Button {").count - 1 == 1)
        #expect(best.contains("chevron.right"))
        #expect(best.contains("openPreview(for: suggestion)"))
        #expect(!best.contains("\"Details\""))
        #expect(!best.contains("\"Another\""))
        #expect(!sheet.contains("strength.add.best.add"))
        #expect(!sheet.contains("Text(\"Add\").frame(maxWidth: .infinity)"))
    }

    @Test func se11StrengthSummaryToolbarDropsEditAndSheetOwnsIt() throws {
        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        #expect(summary.contains("onEdit: onEdit"))
        #expect(summary.contains("if data.kind != .strength, let onEdit"))
        #expect(summary.contains("} else if data.kind != .strength, onEditCardioMinutes != nil"))
        let redesign = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Redesign.swift")
        #expect(redesign.contains("var onEdit: (() -> Void)? = nil"))
        let sheets = try source("Cadence/Cadence/Features/Workout/StrengthSummarySheets.swift")
        #expect(sheets.contains("if let onEdit"))
        #expect(sheets.contains("summary.exercises.edit"))
    }

    @Test func se12ExerciseSummaryRowsShowFullSetDetailsAndEditOrSlideDelete() throws {
        let sheets = try source("Cadence/Cadence/Features/Workout/StrengthSummarySheets.swift")
        let rowStart = try #require(sheets.range(of: "private func exercisesRow"))
        let rowEnd = try #require(sheets.range(of: "private func fullSetDetail", range: rowStart.upperBound..<sheets.endIndex))
        let row = String(sheets[rowStart.lowerBound..<rowEnd.lowerBound])
        #expect(!row.contains("ExerciseThumbnail("))
        #expect(row.contains("fullSetDetail(line)"))
        #expect(sheets.contains("WorkoutSummaryPresenter.setLine("))
        #expect(sheets.contains("summary.exercises.edit"))
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        #expect(card.contains(".swipeToDelete(enabled: !isExpanded"))
        #expect(card.contains("String(localized: \"Remove exercise\")"))
        #expect(card.contains("setToDelete = set"))
    }

    // MARK: - HR1–HR4 heart rate connectivity

    @Test @MainActor func hr1StrengthWatchHRRecoversAfterTimeoutOrFailure() {
        let relay = WatchHRRelay()
        let request = UUID()
        let start = Date(timeIntervalSince1970: 100)
        relay.begin(requestID: request, now: start)
        relay.timeout()
        #expect(relay.receive(bpm: 132, requestID: request, now: start.addingTimeInterval(20)))
        #expect(relay.freshBPM(at: start.addingTimeInterval(20)) == 132)

        let failed = WatchHRRelay()
        let other = UUID()
        failed.begin(requestID: other, now: start)
        failed.fail("network")
        #expect(failed.receive(bpm: 128, requestID: other, now: start.addingTimeInterval(2)))
        #expect(failed.freshBPM(at: start.addingTimeInterval(2)) == 128)
        #expect(!failed.receive(bpm: 128, requestID: UUID(), now: start.addingTimeInterval(2)))
    }

    @Test func hr1StrengthLiveWiringUsesExpectedTypeAndFlushPromotesDurableHR() throws {
        let model = try source("Cadence/Cadence/App/AppModel.swift")
        #expect(model.contains("watchHRExpectedWorkoutType = rawType"))
        #expect(model.contains("expectedType: expectedType"))
        #expect(model.contains("_ = recorder.flush()"))
        #expect(model.contains("promoteDurableWatchHR(parsed, now: Date())"))
        #expect(model.contains("func promoteDurableWatchHR("))
    }

    @Test func hr2CardioHRUsesReportedWorkoutTypeAndMirrorRoute() throws {
        let id = WatchHRConnectionIdentity(phoneSessionID: UUID(), requestID: UUID())
        let report = WatchHRStateReport(
            protocolVersion: 2, isWorkoutActive: true, healthKitRunning: true,
            workoutType: "run", adoptedRequestID: id.requestID,
            adoptedPhoneSessionID: id.phoneSessionID, awaitingAdoption: false)
        #expect(WatchHRConnection.decide(report: report, expecting: id,
                                         expectedType: "run") == .accept)
        #expect(WatchHRConnection.decide(report: report, expecting: id,
                                         expectedType: "strength") == .conflict(.requestMismatch))
        let model = try source("Cadence/Cadence/App/AppModel.swift")
        #expect(model.contains("applyWatchStateReply"))
        #expect(model.contains("handleMirroredHeartRate"))
        let relay = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WatchHRRelay.swift")
        #expect(relay.contains("case .timedOut, .failed, .actionRequired, .unavailable:"))
    }

    @Test func hr3StrengthConnectHeartRateOffersNoHeartRateEstimate() throws {
        let overlays = try source("Cadence/Cadence/Features/Home/HomeView+DashboardOverlays.swift")
        #expect(overlays.contains("showsIntensityEstimate: true"))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("HRConnectView(workoutType: nil, showsIntensityEstimate: true,"))
        let leaves = try source("Cadence/Cadence/Features/Shared/PreWorkoutHRLeaves.swift")
        #expect(leaves.contains("Text(\"No heart rate? Estimate intensity\")"))
        let connect = try source("Cadence/Cadence/Features/Shared/HRConnectView.swift")
        #expect(connect.contains("No heart rate? Estimate intensity"))
    }

    @Test func hr4ConnectHeartRateDetailsAreHiddenByDefault() throws {
        let view = try source("Cadence/Cadence/Features/Shared/PreWorkoutHRView.swift")
        #expect(view.contains("@State private var showsDetails = false"))
        #expect(view.contains("Text(showsDetails ? \"Hide details\" : \"Show details...\")"))
        #expect(view.contains("prehr.details.toggle"))
        let detailStart = try #require(view.range(of: "if showsDetails {"))
        let details = String(view[detailStart.lowerBound...].prefix(1_500))
        #expect(details.contains("Use a Bluetooth chest strap or Apple Watch"))
        #expect(view.components(separatedBy: "Use a Bluetooth").count - 1 == 1,
                "The strap/Watch text must only appear behind Show details")
        #expect(details.contains("Cladiron opens on your Apple Watch by itself."))
        #expect(details.contains("You can also start an exercise directly in Cladiron on your Apple Watch."))
        #expect(details.contains("No heart rate arrived from your Apple Watch."))
        #expect(details.contains("prehr.details"))
        let leaves = try source("Cadence/Cadence/Features/Shared/PreWorkoutHRLeaves.swift")
        #expect(!leaves.contains("prehr.watch.instructions"))
    }

    // MARK: - CA1 and CA3 cardio setup alignment / bottom start

    @Test func ca1CardioSetupUsesPlainLeftAlignedHero() throws {
        let hero = try source("Cadence/Cadence/Features/Shared/RedesignPhase4Components.swift")
        #expect(hero.contains("var isPlain = false"))
        #expect(hero.contains(".padding(.horizontal, isPlain ? 0 : CadenceTheme.cardInset)"))
        for path in [
            "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift",
            "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift",
        ] {
            #expect(try source(path).contains("isPlain: true"), "\(path)")
        }
    }

    @Test func ca3StartSitsAtTheBottomOutsideSettingsCard() throws {
        for path in [
            "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift",
            "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift",
        ] {
            let view = try source(path)
            let bottom = try #require(view.range(of: ".safeAreaInset(edge: .bottom, spacing: 0)"))
            let start = try #require(view.range(of: "CadencePrimaryButton(title: \"Start\"", range: bottom.lowerBound..<view.endIndex))
            #expect(start.lowerBound > bottom.lowerBound, "\(path)")
            let optionsStart = try #require(view.range(of: "private var optionsSheet"))
            let optionsTail = String(view[optionsStart.lowerBound...])
            #expect(optionsTail.contains("rowsCard"), "\(path) secondary controls live in options")
        }
    }

    // MARK: - Apple Watch W1–W20

    @Test func w1w2w3ExerciseListHasNoImagesAndIsModal() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(!home.contains("WatchExerciseThumbnail("))
        #expect(!home.contains("WatchExerciseImageLoader"))
        let addStart = try #require(home.range(of: "title: String(localized: \"Add exercise\")"))
        let addTail = String(home[addStart.lowerBound...].prefix(300))
        #expect(!addTail.contains("icon: \"plus\""))
        #expect(addTail.contains("showsChevron: true"))
        #expect(home.contains("if let onDismiss"))
        #expect(home.contains("watchStrength.exercises.dismiss"))
        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains("enum Page: Hashable { case summary, setEntry, heart }"))
        #expect(!strength.contains("Page.exercises"))
        #expect(!strength.contains("findExercise"))
        #expect(strength.contains("fullScreenCover(isPresented: $showingExercises)"))
        #expect(strength.contains("onShowSets: { showingExercises = true }"))
    }

    @Test func w4w5w6w7w8SetEntryAndRestFollowFieldReport() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(keypad.contains("WatchSetFullWidthRowButton(title: \"Details\""))
        #expect(keypad.contains("WatchSetFullWidthRowButton(title: \"More\""))
        #expect(keypad.components(separatedBy: "systemImage: nil").count - 1 >= 2)
        #expect(!keypad.contains("systemImage: \"info.circle\""))
        #expect(!keypad.contains("systemImage: \"ellipsis\""))
        #expect(keypad.contains("@FocusState private var crownFocused: Bool"))
        #expect(keypad.contains(".focused($crownFocused)"))
        #expect(keypad.contains(".digitalCrownRotation(crownBinding"))
        #expect(keypad.contains("crownFocused = true"))

        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("floatingAdvanceButton"))
        #expect(rest.contains(".safeAreaInset(edge: .bottom, spacing: 0)"))
        #expect(rest.contains("Image(systemName: WatchSetEntryPresentation.logButtonSystemImage)"))
        #expect(!rest.contains("+30s"))
        #expect(!rest.contains("Button(\"Skip\")"))
        #expect(!rest.contains("nextSetFields"))
        #expect(!rest.contains("weightField("))
        #expect(!rest.contains("repsField"))
        #expect(!rest.contains("Edit Last Set"))
        #expect(rest.contains("watchRest.nextSet"))
        #expect(rest.contains("watchRest.floatingAdvance"))

        #expect(WatchSetEntryPresentation.metricFieldMinHeight == 44)
        let rows = try watch("WatchSetExtraRows.swift")
        #expect(rows.contains("WatchSetEntryPresentation.metricFieldMinHeight"))
        let components = try watch("WatchKitComponents.swift")
        #expect(components.contains("WatchSetEntryPresentation.metricFieldMinHeight"))
    }

    @Test func w9FindIsRemovedFromTopLevelStrengthPager() throws {
        let strength = try watch("WatchStrengthView.swift")
        #expect(!strength.contains("findExercise"))
        #expect(!strength.contains("WatchAddExerciseView(") || strength.contains("showingAddExercise"))
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains("WatchAddExerciseMenuView("))
        #expect(home.contains("requestAddPicker(.find)"))
        #expect(home.contains("requestAddPicker(.coach)"))
        let menu = try watch("WatchAddExerciseMenuView.swift")
        #expect(menu.contains("title: String(localized: \"Find Exercise\")"))
        #expect(menu.contains("watchAddExercise.menu.find"))
    }

    @Test func w10PartnersHasOneDoneAndNoReorderControls() throws {
        // Redesigned 2026-12-25: one shared list, only partners, checks and Done.
        let partners = try watch("WatchPartnersView.swift") + watch("WatchPartnerList.swift")
        #expect(!partners.contains("isReordering"))
        #expect(!partners.contains("movePerformerAtRotationOffset"))
        #expect(!partners.contains("Section("))
        #expect(partners.components(separatedBy: "\"Done\"").count - 1 == 1)
        #expect(!partners.contains("WatchBackButton"))
        #expect(partners.contains(".watchScreenTitle(\"Partners\", showsBack: false)"))
    }

    @Test func w11StrengthSummaryScopesHRAndCardioAttributionToCurrentWorkout() throws {
        let stale = HRSamplePoint(t: 5_000, bpm: 150)
        let current = HRSamplePoint(t: 120, bpm: 120)
        #expect(HRSampleNormalizer.normalize([stale], duration: 600).isEmpty)
        #expect(HRSampleNormalizer.normalize([stale, current], duration: 600).map(\.bpm) == [120])
        let manager = try watch("WatchWorkoutManager.swift")
        #expect(manager.contains("finalizedStrengthCapture = nil"))
        #expect(manager.contains("hrRecorder.reset()"))
        #expect(manager.contains("maxHeartRate = nil"))
        #expect(manager.contains("savedSummary = nil"))
        #expect(manager.contains("sessionStart = nil"))
        #expect(manager.contains("elapsedTracker.reset()"))
        #expect(manager.contains("strengthPause.clear()"))
        let overlay = try watch("WatchWorkoutManager+WeekOverlay.swift")
        #expect(overlay.contains("let duration = model.durationSeconds"))
        #expect(overlay.contains("HRSampleNormalizer.normalize(raw, duration: duration)"))
        #expect(overlay.contains("finalizeStrengthHRCapture(duration: duration)"))
        #expect(overlay.contains("hrRecorder.finalSamples(duration: window)"))
    }

    @Test func w12DismissIsInCardioScrollContentNotFloating() throws {
        let setup = try watch("WatchCardioSetupView.swift") + watch("WatchCardioSetupView+Page.swift")
        // Only Start may stay in reach at the bottom; Dismiss scrolls with the page.
        for inset in setup.components(separatedBy: "safeAreaInset(edge: .bottom").dropFirst() {
            #expect(!inset.contains("WatchBackButton"))
        }
        #expect(setup.contains("WatchBackButton { dismiss() }"))
        #expect(setup.contains("watch.cardio.dismiss"))
        #expect(setup.contains("WatchBackButton { stage = .setup }"))
        #expect(setup.contains(".watchScreenTitle(ticker: displayName, showsBack: false)"))
        let picker = try watch("WatchIntervalPickerView.swift")
        #expect(picker.contains("WatchBackButton { dismiss() }"))
        #expect(picker.contains("watchIntervals.dismiss"))
        let boxing = try watch("WatchCardioModeViews.swift")
        #expect(boxing.contains("boxingSetup.dismiss"))
        #expect(boxing.contains("boxingRounds.dismiss"))
    }

    @Test func w13IntervalRowsOpenDetailsAndSelectThroughPrimaryAction() throws {
        let picker = try watch("WatchIntervalPickerView.swift")
        #expect(!picker.contains("info.circle"))
        #expect(!picker.contains("watch.interval.info.") || picker.contains("watch.interval.info.select"))
        #expect(picker.contains("@State private var detailOption: IntervalProtocolOption?"))
        #expect(picker.contains(".sheet(item: $detailOption)"))
        #expect(picker.contains("actionTitle: option.id == selectedID"))
        #expect(picker.contains("onAction:"))
        #expect(picker.contains("detailOption = nil"))
        #expect(picker.contains("onSelect(option.id)"))
        #expect(picker.contains("watch.interval.info.select"))
        #expect(picker.contains("Button(\"Back\")"))
        let setup = try watch("WatchCardioSetupView.swift")
        #expect(setup.contains("@State private var infoOption: IntervalProtocolOption?"))
        #expect(setup.contains(".sheet(item: $infoOption)"))
        #expect(setup.contains("selectInterval(option)"))
    }

    @Test func w14EveryCardioSummaryShowsMaxHRAndIntensityCredit() throws {
        for name in ["WatchCardioSummaryView.swift", "WatchIntervalSummaryView.swift"] {
            let view = try watch(name)
            #expect(view.contains("String(localized: \"Max HR\")"), "\(name)")
            #expect(view.contains("String(localized: \"Light\")"), "\(name)")
            #expect(view.contains("String(localized: \"Moderate\")"), "\(name)")
            #expect(view.contains("String(localized: \"Vigorous\")"), "\(name)")
            #expect(view.contains("String(localized: \"Cardio attr\")"), "\(name)")
            #expect(view.contains("CardioMinutesDisplay.zone("), "\(name)")
        }
        let cardio = try watch("WatchCardioSummaryView.swift")
        #expect(cardio.contains("private var maximumHeartRate: Double?"))
        #expect(cardio.contains("WatchCardioMinutesSummary.make(summary: stored)"))
        let interval = try watch("WatchIntervalSummaryView.swift")
        #expect(interval.contains("private func maximumHeartRate("))
        #expect(interval.contains("private func intensityDetail("))
    }

    @Test func w15IntervalWarmUpFaceHasNoControls() throws {
        let phases = try watch("WatchIntervalPhaseViews.swift")
        let start = try #require(phases.range(of: "struct WatchIntervalPhaseTimerFace"))
        let end = try #require(phases.range(of: "struct WatchIntervalWorkRestFace", range: start.upperBound..<phases.endIndex))
        let timerFace = String(phases[start.lowerBound..<end.lowerBound])
        #expect(!timerFace.contains("onPause"))
        #expect(!timerFace.contains("onSkip"))
        #expect(!timerFace.contains("onAddMinute"))
        #expect(!timerFace.contains("safeAreaInset"))
        #expect(!timerFace.contains("WatchSetActionButtonStyle"))
        #expect(phases.contains("struct WatchIntervalControlsPage"))
        #expect(phases.contains("onSkip"))
        let interval = try watch("WatchIntervalView.swift")
        #expect(interval.contains("WatchIntervalPhaseTimerFace(runner: runner)"))
    }

    @Test func w16NoDismissIsFloatingOnAnyWatchFace() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(!chrome.contains("safeAreaInset(edge: .bottom"))
        #expect(!chrome.contains("watch.bottomActions"))
        #expect(!chrome.contains("showsFooter"))
        for file in try allSwiftFiles(under: "Cadence/Cadence Watch App Watch App") {
            #expect(!file.1.contains("watch.bottomActions"), "\(file.0)")
            #expect(!file.1.contains("showsFooter"), "\(file.0)")
            var search = file.1.startIndex
            while let range = file.1.range(of: ".safeAreaInset(edge: .bottom", range: search..<file.1.endIndex) {
                let tail = String(file.1[range.lowerBound...].prefix(700))
                #expect(!tail.contains("WatchBackButton"), "\(file.0) floats Dismiss in a footer")
                #expect(!tail.contains("Label(\"Dismiss\""), "\(file.0) floats Dismiss in a footer")
                search = range.upperBound
            }
        }
        for name in [
            "WatchCardioSetupView.swift", "WatchIntervalPickerView.swift",
            "WatchCardioModeViews.swift", "WatchIntervalSetupView.swift",
            "WatchSettingsView.swift", "WatchUnitsView.swift", "WatchAboutView.swift",
        ] {
            let view = try watch(name)
            #expect(!view.contains("safeAreaInset(edge: .bottom"), "\(name)")
            #expect(view.contains("WatchBackButton"), "\(name) must place Dismiss in scroll content")
        }
    }

    @Test func w17w18w19YogaSpacingSummaryButtonsAndAlwaysTicker() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        let activeStart = try #require(player.range(of: "private var activePosePage"))
        let activeEnd = try #require(player.range(of: "private func statusLine", range: activeStart.upperBound..<player.endIndex))
        let active = String(player[activeStart.lowerBound..<activeEnd.lowerBound])
        #expect(active.contains("VStack(spacing: 0)"))
        #expect(active.contains("WatchYogaPoseImage(media: step.pose.media)"))
        let timerStart = try #require(active.range(of: "WatchMetricText(text: timeText(runner.remainingSeconds)"))
        let timerTail = String(active[timerStart.lowerBound...].prefix(320))
        #expect(timerTail.contains(".padding(.top, 5)"))
        #expect(player.contains(".watchScreenTitle(alwaysTicker: navigationTitleText)"))
        #expect(player.contains("runner.jump(to: index)"))

        let pause = try watch("WatchYogaPauseSummaryView.swift")
        #expect(pause.components(separatedBy: "Button {").count - 1 == 4)
        #expect(pause.contains("YogaSummaryFaceButton(title: runner.isPaused ? \"Resume\" : \"Pause\""))
        #expect(pause.contains("YogaSummaryFaceButton(title: \"End\""))
        #expect(pause.contains("YogaSummaryFaceButton(title: \"Skip\""))
        #expect(pause.contains("YogaSummaryFaceButton(title: \"Poses\""))
        #expect(pause.contains("GridItem(.flexible(), spacing: 6)"))
        #expect(!pause.contains("WatchTitleSubtitleCard"))
        #expect(!pause.contains("remainingText"))
        #expect(!pause.contains("onAddThirty"))
        #expect(!pause.contains("onBack"))

        let ticker = try watch("WatchTickerTitle.swift")
        #expect(ticker.contains("var alwaysScroll = false"))
        #expect(ticker.contains("alwaysScroll || WatchTickerPresentation.needsScroll"))
        #expect(ticker.contains("func watchScreenTitle(alwaysTicker title: String)"))
        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains("extension VerticalAlignment"))
        #expect(chrome.contains("static let basealign = VerticalAlignment(WatchClockBaseline.self)"))
        #expect(chrome.contains("HStack(alignment: .basealign, spacing: 0)"))
        #expect(chrome.contains(".alignmentGuide(.basealign)"))
        #expect(chrome.contains("case alwaysTicker(String, maxWidth: CGFloat)"))
    }

    @Test func w20NoDismissWhereDoneAlreadyExists() throws {
        for name in ["WatchYogaSummaryView.swift", "WatchStrengthSummaryView.swift",
                     "WatchCardioSummaryView.swift", "WatchIntervalSummaryView.swift"] {
            let view = try watch(name)
            #expect(view.contains("Button(\"Done\")"), "\(name) must retain Done")
            #expect(!view.contains("WatchBackButton"), "\(name) must not add Dismiss when Done exists")
            #expect(!view.contains("Label(\"Dismiss\""), "\(name)")
        }
        let yoga = try watch("WatchYogaSummaryView.swift")
        #expect(yoga.contains(".watchScreenTitle(\"Summary\", showsBack: false)"))
        for file in try allSwiftFiles(under: "Cadence/Cadence Watch App Watch App") {
            if file.0.hasSuffix("WatchKitComponents.swift") { continue }
            if file.0.hasSuffix("WatchStrengthView.swift") { continue } // alert cancel role, not a Dismiss control
            #expect(!file.1.contains("Label(\"Dismiss\""), "\(file.0) still has a standalone Dismiss label")
        }
    }
}
