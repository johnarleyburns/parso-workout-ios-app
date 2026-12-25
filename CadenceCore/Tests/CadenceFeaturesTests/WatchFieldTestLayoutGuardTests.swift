import Foundation
import Testing

/// Structural guards for the Watch field-testing batch. SwiftUI composition
/// cannot be rendered by the headless host suite, so these tests keep the
/// requested controls, titles, back paths and compact spacing in the shipped
/// production views.
struct WatchFieldTestLayoutGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CadenceFeaturesTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // CadenceCore
            .deletingLastPathComponent() // repo root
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

    @Test func homeRowsUseCompactInsetsInsteadOfListDefaultSpacing() throws {
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("WatchCompactHomeList"))
        let rows = try watch("WatchHomeStartControls.swift")
            + (try watch("WatchHomeChoiceRows.swift"))
        #expect(rows.contains("defaultMinListRowHeight"))
        #expect(rows.contains(".listRowInsets("))
        #expect(rows.contains("bottom: 3"))
        #expect(rows.contains("minHeight: 44"))
        #expect(rows.contains(".watchBodySemibold()"))
    }

    @Test func liftDoesNotBlankAndReloadOnEveryBodyUpdate() throws {
        let lift = try watch("WatchHomeSuggestedStrengthView.swift")
        #expect(lift.contains("WatchSuggestedStrengthRefreshPolicy"))
        #expect(!lift.contains(".task(id: manager.mesocycleMirrorRevision)"))
    }

    @Test func liftPreviewExposesWhyThisWorkout() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("WatchLiftWhyPresentation"))
        #expect(preview.contains("WatchLiftWhyView"))
    }

    @Test func warmUpAndCoolDownShareOneBottomToolbarWithZoneText() throws {
        let phase = try watch("WatchPhaseTimerView.swift")
        #expect(phase.contains("WatchSetActionButtonStyle"))
        #expect(phase.contains("WatchSetEntryPresentation.logButtonSystemImage"))
        #expect(phase.contains("WatchHeartRateZoneText.code"))
        #expect(phase.contains(".watchScreenTitle"))
        #expect(!phase.contains("circleButton"))
        #expect(!phase.contains("pause"))
        #expect(!phase.contains("WARM-UP"))
        #expect(!phase.contains("COOL-DOWN"))

        let warmUp = try watch("WatchWarmUpView.swift")
        #expect(warmUp.contains("WatchPhaseTimerView"))
        #expect(warmUp.contains("WatchPhasePresentation.warmUpTitle"))
        #expect(!warmUp.contains("+5 min"))
        #expect(!warmUp.contains("watchWarmup.addFiveMinutes"))
        #expect(!warmUp.contains("Button(\"Skip\")"))

        let coolDown = try watch("WatchCoolDownView.swift")
        #expect(coolDown.contains("WatchPhaseTimerView"))
        #expect(coolDown.contains("WatchPhasePresentation.coolDownTitle"))
        #expect(coolDown.contains("watchCooldown.end"))
        #expect(!coolDown.contains("+5 min"))
        #expect(!coolDown.contains("watchCooldown.addFiveMinutes"))
        #expect(!coolDown.contains("pause"))
    }

    @Test func setEntryIsTightAndLogsWithAnUnboxedCheckbox() throws {
        let set = try watch("WatchSetKeypadView.swift")
        #expect(set.contains("WatchSetEntryPresentation.logButtonSystemImage"))
        let fields = try watch("WatchSetFieldsView.swift")
        #expect(fields.contains("String(localized: \"reps\")"))
        #expect(!fields.contains("\"rps\""))
        #expect(set.contains("WatchSetEntryPresentation.headerSpacing"))
        #expect(set.contains("WatchSetEntryPresentation.fieldTopSpacing"))
        let components = try watch("WatchKitComponents.swift")
        #expect(components.contains(".watchTitle()"))
        #expect(components.contains(".padding(.top, 1)"))
        #expect(components.contains(".padding(.bottom, 0)"))
        #expect(!set.contains(".borderedProminent"))
        #expect(!set.contains("Text(\"Log\")"))
        #expect(!set.contains("lineLimit(2, reservesSpace: true)"))
    }

    @Test func summaryPageIsTitledAndShowsRingsInsteadOfActionTiles() throws {
        let pages = try watch("WatchStrengthPages.swift")
        #expect(pages.contains("watchManager.isPaused ? \"Paused\" : \"Controls\""))
        #expect(pages.contains(".watchScreenTitle(verbatim: pageTitle, showsBack: false)"))
        #expect(pages.contains("WatchStrengthControlsTimePresentation"))
        #expect(pages.contains("Time remaining"))
        #expect(pages.contains("watchStrength.pause"))
        #expect(pages.contains("watchStrength.finish"))
        #expect(pages.contains("watchStrength.partners"))
        #expect(pages.contains("watchStrength.sets"))
        #expect(pages.contains("WatchStrengthControlsPresentation.finishConfirmationTitle"))
        #expect(pages.contains("WatchPhasePresentation.endSystemImage"))
        #expect(!pages.contains("Water Lock"))
        #expect(!pages.contains("deleteWorkout"))
        #expect(!pages.contains("confirmDiscard"))
    }

    @Test func exercisePlanHasNoSuggestButton() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(!home.contains("watchStrength.suggestExercise"))
        #expect(!home.contains("showingSuggestion"))
        #expect(!home.contains("WatchSuggestedExerciseView("))
        // Lift scrolling: lazy rows and cached presentations, not a List that
        // recomputes every planned/completed count while scrolling.
        #expect(home.contains("ScrollView"))
        #expect(home.contains("LazyVStack"))
        #expect(home.contains("rowPresentations"))
        #expect(home.contains("refreshRowPresentations()"))
    }

    @Test func restOmitsTheRestingAfterRow() throws {
        let rest = try watch("WatchRestView.swift")
        #expect(!rest.contains("Resting after"))
        #expect(rest.contains("model.currentPerformerName"))
        #expect(!rest.contains("WatchMetricField("))
        #expect(!rest.contains("WatchSetFieldsLayout"))
        let nextExerciseTitle = try #require(rest.range(of: "private var nextExerciseTitle: String"))
        let titleChunk = String(rest[nextExerciseTitle.lowerBound...].prefix(300))
        #expect(titleChunk.contains("restExercise?.name.localizedExerciseName"))
        #expect(rest.contains(".watchScreenTitle(verbatim: nextExerciseTitle, showsBack: false)"))
        #expect(!rest.contains("Text(nextExerciseTitle)"))
        #expect(!rest.contains("WatchPageHeader(title: \"Workout\")"))
        #expect(!rest.contains("ToolbarItem("))
        #expect(rest.contains("ScrollView"))
        #expect(!rest.contains("ViewThatFits"))
    }

    @Test func liftPreviewOpensAddExerciseInsteadOfSuggest() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("WatchPreviewAddExerciseView"))
        #expect(preview.contains("Add exercise"))
        #expect(!preview.contains("Label(\"Suggest\""))
        #expect(!preview.contains("WatchPreviewExerciseSuggestionView"))
    }

    @Test func addExerciseUsesAScrollBackAndSearchFirstList() throws {
        let add = try addExerciseSource()
        #expect(add.contains("mode.pageTitle"))
        #expect(add.contains(".watchScreenTitle(verbatim: pageTitleText, showsBack: false)"))
        #expect(add.contains("previewEntry = nil"))
        #expect(add.contains("Create exercise"))
        #expect(add.contains("WatchAddExerciseSuggestionPresentation.rowIdentifierPrefix"))
        #expect(add.contains("WatchExerciseSuggestionGuard"))
        #expect(!add.contains("watchAddExercise.cancel"))
        #expect(!add.contains("findEntryScreen"))
        #expect(add.contains("TextField(\"Exercise name\""))
        #expect(!add.contains("hasSubmittedSearch"))
        #expect(!add.contains("watchAddExercise.matchesHeader"))
        #expect(add.contains("listSectionSpacing(.compact)"))
        #expect(!add.contains("customExerciseButton"))
    }

    @Test func addExerciseSearchPrecomputesRowsOffTheMainThread() throws {
        let add = try watch("WatchAddExercisePicker.swift")
        #expect(add.contains("Task.detached"))
        #expect(add.contains("WatchAddExerciseSearchRow"))
        #expect(add.contains("displayName: $0.name.localizedExerciseName"))
    }

    @Test func addCustomIsTheLastRowInAddExercise() throws {
        let add = try watch("WatchAddExercisePicker.swift")
        let results = try #require(add.range(of: "searchPhaseContent"))
        let custom = try #require(add.range(of: "if mode.showsCustomExercise { addCustomRow }"))
        #expect(results.lowerBound < custom.lowerBound)
        #expect(!add.contains("queryIsEmpty"))
    }

    @Test func liftPreviewUsesTheBriefTitleAndLongPressDelete() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("navigationTitleText"))
        #expect(preview.contains("\"Strength\""))
        #expect(!preview.contains(".navigationTitle(launch.title)"))
        #expect(preview.contains("simultaneousGesture(LongPressGesture(minimumDuration: 0.6)"))
        #expect(preview.contains("exerciseAction"))
        #expect(preview.contains("Swap Exercise"))
        #expect(preview.contains("Delete Exercise"))
        #expect(preview.contains("This removes the exercise from this Strength plan."))
    }

    @Test func partnersShowsKnownPartnersAndOffersAWayBack() throws {
        let list = try watch("WatchPartnerList.swift")
        #expect(list.contains("Button(\"Done\")"))
        #expect(list.contains("checkmark.circle.fill"))
        for name in ["WatchPartnersView.swift", "WatchStrengthPreviewPickers.swift"] {
            let screen = try watch(name)
            #expect(screen.contains("WatchPartnerList("), "\(name)")
            #expect(screen.contains("WatchPartnerDirectory.roster("), "\(name)")
            #expect(screen.contains("manager.recentPartnerNames"), "\(name)")
        }
    }

    @Test func liftTermIsUsedInsteadOfPersonalizedWorkout() throws {
        let generator = try source("CadenceCore/Sources/CadenceCore/SuggestedWorkoutGenerator.swift")
        #expect(generator.contains("case .personalized:"))
        #expect(generator.contains("\"Lift\""))
        let presenter = try source("CadenceCore/Sources/CadenceWorkoutFeatures/SuggestedWorkoutPresenter.swift")
        #expect(presenter.contains("\"Lift\""))
        #expect(!presenter.contains("View Personalized Workout"))
    }

    @Test func watchFinishesReturnToTheHomeFace() throws {
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("activeIntervalSession = nil"))
        #expect(root.contains("activeCardioKind = nil"))
        #expect(root.contains("homeSelection.dismissStart()"))
        #expect(root.components(separatedBy: "returnToHome()").count - 1 >= 4)
    }

    @Test func watchLauncherGetsAFreshNavigationStackAfterFinishingASession() throws {
        let root = try watch("WatchRootView.swift")
        // The launcher can otherwise restore the cardio setup destination after
        // Summary > Done even though the launch choice was cleared.
        #expect(root.contains(".id(homeResetToken)"),
                "Returning home must rebuild the launcher NavigationStack")
        let returnToHome = root.components(separatedBy: "private func returnToHome()")
            .last?
            .components(separatedBy: "var body")
            .first ?? ""
        #expect(returnToHome.contains("activeIntervalSession = nil"))
        #expect(returnToHome.contains("activeCardioKind = nil"))
        #expect(returnToHome.contains("activeCardioSpec = nil"))
    }

    @Test func muscleCoverageSitsBetweenWeekAndHistory() throws {
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("WatchWeekView("))
        #expect(root.contains("WatchMuscleCoverageView(summary:"))
        #expect(root.contains("WatchMyWorkoutsView("))
        let week = try #require(root.range(of: "WatchWeekView("))
        let coverage = try #require(root.range(of: "WatchMuscleCoverageView(summary:"))
        let history = try #require(root.range(of: "WatchMyWorkoutsView("))
        #expect(week.lowerBound < coverage.lowerBound && coverage.lowerBound < history.lowerBound)
        let muscles = try watch("WatchMuscleCoverageView.swift")
        #expect(muscles.contains("MuscleMapLayout.colourLayers"))
        #expect(muscles.contains("MuscleGroup.canonicalOrder"))
        #expect(muscles.contains("ScrollView"))
    }

    @Test func watchHomeUsesRecentCardioAndKeepsYogaReachable() throws {
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("recentCardioTypes"))
        #expect(root.contains("WatchAllCardioPicker"))
        #expect(root.contains("watch.yoga.entry"))
        #expect(root.contains("showingAllCardio"))
        let rows = try watch("WatchHomeChoiceRows.swift")
        #expect(rows.contains("HomeStartList.rows(recentCardio:"))
        #expect(rows.contains("HomeRecentCardioChoices.visibleLimit"))
        #expect(rows.contains("watch.workoutChoice.moreCardio"))
        #expect(!rows.contains("HomeWorkoutStartChoice.cardioChoices"))
    }

    @Test func watchRestScreenshotUsesTheRealRestScreen() throws {
        let support = try watch("WatchScreenshotSupport.swift")
        #expect(support.contains("wantsRestScreenshot"))
        #expect(support.contains("prepareRestScreenshotIfNeeded"))
        #expect(support.contains("model.logSet()"))
        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains("prepareRestScreenshotIfNeeded(m)"))
        #expect(strength.contains("!WatchScreenshotSupport.isScreenshotLaunch"))
        let root = try watch("WatchRootView+Screenshots.swift")
        #expect(root.contains("WatchScreenshotSupport.wantsRestScreenshot"))
        #expect(root.contains("screenshotStrength = true"))
        let rootView = try watch("WatchRootView.swift")
        #expect(rootView.contains("} else if screenshotStrength {"))
        #expect(rootView.contains("screenshotStrengthDestination"))
        #expect(!rootView.contains("navigationDestination(isPresented: $screenshotStrength)"))
    }

    @Test func watchHomeOnlyBuildsTheVisiblePagedContent() throws {
        let root = try watch("WatchRootView.swift")
        #expect(root.contains("isActive: launcherPage == 1"))
        #expect(root.contains("isActive: launcherPage == 2"))
        for name in ["WatchWeekView.swift", "WatchMuscleCoverageView.swift", "WatchMyWorkoutsView.swift"] {
            let view = try watch(name)
            #expect(view.contains("if isActive"), "\(name)")
            #expect(view.contains("Color.clear"), "\(name)")
        }
    }

    @Test func watchHiddenPlanPageDoesNotRefreshEveryRow() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains("var isVisible: Bool = true"))
        #expect(home.contains("if isVisible"))
        #expect(home.contains("Color.clear"))
        let strength = try watch("WatchStrengthView.swift")
        #expect(!strength.contains("Page.exercises"))
        #expect(strength.contains("Page.setEntry"))
    }

    @Test func pausedAndEndedStatesUseTheRequestedColours() throws {
        let pages = try watch("WatchStrengthPages.swift")
        #expect(pages.contains("watchStrength.resume"))
        #expect(pages.contains("onEndNow"))
        #expect(pages.contains("watchStrength.finish.endNow"))
        #expect(pages.contains(".tint(.red)"))
        #expect(!pages.contains("watchStrength.pauseReason"))

        let coolDown = try watch("WatchCoolDownView.swift")
        #expect(coolDown.contains("tint: WatchTone.coolDown"))
        #expect(!coolDown.contains("centerTint"))
        #expect(coolDown.contains("watchSettings.workoutSounds"))
    }

    @Test func workoutHistoryDeletesOnLongPress() throws {
        let history = try watch("WatchMyWorkoutsView.swift")
        #expect(history.contains("LongPressGesture(minimumDuration: 0.6)"))
        #expect(history.contains("Delete workout?"))
        #expect(history.contains("action\": \"delete_history\""))
        #expect(history.contains("discardPendingCardioCompletion"))
    }

    @Test func workoutAndHiitBoundariesUseThreeCues() throws {
        let triple = try watch("WatchTripleCue.swift")
        #expect(triple.contains("0..<3"))
        // `opening-closing-bell.mp3` already contains three strikes; playing
        // it once is the three-bell cue. `bells.triple` scheduled it 3×.
        #expect(triple.contains("bells.play(.phase"))
        #expect(!triple.contains("bells.triple"))
        #expect(triple.contains("spokenCuesEnabled"))
        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains("WatchTripleCue.play"))
        let interval = try watch("WatchIntervalView.swift")
        #expect(interval.contains("WatchTripleCue.play"))
        let haptics = try watch("WatchIntervalHaptics.swift")
        #expect(haptics.contains("audio.triple"))
        // Speech replaces haptics and bells at every interval boundary.
        #expect(haptics.contains("if spokenEnabled"))
        #expect(haptics.contains("if !spokenEnabled { device.play(.click) }"))
        let player = try watch("WatchIntervalCuePlayer.swift")
        #expect(player.contains("bells.play(.phase"))
        #expect(!player.contains("bells.triple"))
    }

    @Test func speechReplacesBellsAndTapsAtWorkoutBoundaries() throws {
        let triple = try watch("WatchTripleCue.swift")
        #expect(triple.contains("guard !spokenCuesEnabled else { return }"))
        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("if watchSettings.spokenCues"))
        #expect(rest.contains("WatchWorkoutVoiceCoach.shared.speak(.restComplete"))
        #expect(rest.contains("cues.restComplete"))
        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains("spokenCuesEnabled: watchSettings.spokenCues"))
        #expect(strength.contains("WatchWorkoutVoiceCoach.shared.speak(.workoutComplete"))
    }

    @Test func watchSetEntryLeavesTheWallClockToTheSystemStatusBar() throws {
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
        #expect(!set.contains("WatchStackedPageHeader(title: \"Workout\")"))
        #expect(set.contains("ToolbarItem(placement: .bottomBar)"))
        #expect(!set.contains("WatchToolbarClock"))
        for view in ["WatchSetKeypadView.swift", "WatchRestView.swift",
                     "WatchStrengthHomeView.swift"] {
            #expect(!(try watch(view)).contains("WatchToolbarClock"))
        }
    }

    @Test func workoutTitleStaysCenteredOnTheStablePageHeader() throws {
        let pages = try watch("WatchStrengthPages.swift")
        #expect(pages.contains("watchManager.isPaused ? \"Paused\" : \"Controls\""))
        #expect(pages.contains(".watchScreenTitle(verbatim: pageTitle, showsBack: false)"))
        #expect(!pages.contains("watchManager.isPaused || showingEndConfirmation"))
    }

    @Test func setCardWorkoutTitleSitsTopLeftAboveRPEAndInfo() throws {
        let set = try watch("WatchSetKeypadView.swift")
        #expect(set.contains("private func titleRow"))
        #expect(set.contains("watchSet.more"))
        #expect(!set.contains("watchSet.rpe"))
        #expect(set.contains("watchSet.details"))
        #expect(set.contains("WatchSetHeaderFormat.progressText(card)"))
        #expect(!set.contains("WatchPageHeader(title: \"Workout\")"))

        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains("struct WatchStackedPageHeader"))
        let start = try #require(chrome.range(of: "struct WatchStackedPageHeader"))
        let row = try #require(chrome.range(of: "HStack(spacing: 2)", range: start.upperBound..<chrome.endIndex))
        let titleRow = String(chrome[start.lowerBound..<row.lowerBound])
        #expect(titleRow.contains("WatchPageTitle(title: title, alignment: .leading)"))
        #expect(chrome.contains(".frame(maxWidth: .infinity, alignment: alignment)"))
    }

    @Test func coachPickLoadingIsOneSpinnerRowThenAFullWidthLabel() throws {
        let add = try watch("WatchAddExercisePicker.swift")
        let loading = try #require(add.range(of: "case .calculating:"))
        let chunk = String(add[loading.lowerBound...].prefix(700))
        #expect(chunk.contains("VStack(alignment: .leading"))
        #expect(chunk.contains("ProgressView()"))
        #expect(chunk.contains("Text(\"Finding an exercise…\")"))
        #expect(chunk.contains(".frame(maxWidth: .infinity, alignment: .leading)"))
        #expect(!chunk.contains("HStack(spacing: 6)"))
    }

    @Test func quickCardioPromotesHeartRateAndShowsLaps() throws {
        let cardio = try watch("WatchCardioView.swift")
            + (try watch("WatchCardioMetricFaces.swift"))
            + (try watch("WatchCardioDetailFaces.swift"))
        #expect(cardio.contains("isQuickCardio"))
        #expect(cardio.contains("quickHeartRate"))
        #expect(cardio.contains("WatchMetricText"))
        #expect(cardio.contains("CardioMath.zoneName"))
        #expect(cardio.contains("lapCounter"))
        #expect(cardio.contains("manualLapCount"))
        #expect(cardio.contains("watch.cardio.laps"))
        let controls = try watch("WatchCardioControlsView.swift")
        #expect(controls.contains("controlButton(\"Lap\""))
    }

    @Test func watchFindAndCoachPickAreConceptCards() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains("showingAddMenu"))
        #expect(home.contains("WatchAddExerciseMenuView("))
        #expect(home.contains("fill: WatchTone.accentSoft"))
        let menu = try watch("WatchAddExerciseMenuView.swift")
        #expect(menu.contains("title: String(localized: \"Find Exercise\")"))
        #expect(menu.contains("title: String(localized: \"Coach's Pick\")"))
        #expect(menu.contains("fill: WatchTone.accentSoft"))
    }

    @Test func watchFindExerciseOpensTheEntrySurfaceImmediately() throws {
        let add = try addExerciseSource()
        #expect(!add.contains("Text(\"Exercise name\")"))
        #expect(add.contains("TextField(\"Exercise name\""))
        #expect(add.contains("await Task.yield()"))
        #expect(!add.contains("milliseconds(250)"))
    }

    @Test func watchRestUsesALinearCountdownLayout() throws {
        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("savedBlock"))
        #expect(rest.contains("restRing"))
        #expect(rest.contains("Text(\"Saved\")"))
        #expect(!rest.contains("Edit Last Set"))
        #expect(!rest.contains("WatchSetFieldsLayout"))
        #expect(!rest.contains("+30s"))
        #expect(rest.contains("floatingAdvanceButton"))
        #expect(!rest.contains(".navigationTitle(\"Rest\")"))
        #expect(!rest.contains("WatchPageHeader(title: \"Workout\")"))
        #expect(!rest.contains("WatchToolbarClock"))
    }

    @Test func planPageKeepsAStableHeaderAndCarriesTheRepScheme() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(!home.contains(".navigationBarHidden(true)"))
        #expect(home.contains(".watchScreenTitle(\"Exercises\", showsBack: false)"))
        #expect(home.contains("watchStrength.repScheme"))
        #expect(home.contains("RepSchemePreset.all"))
        #expect(!home.contains("WatchToolbarClock"))
        #expect(home.contains(".watchBodySemibold()") || home.contains(".watchBody()"))
    }

    @Test func phoneWorkoutCopyFitsAboveTheStopButton() throws {
        let phone = try watch("WatchPhoneWorkoutView.swift")
        #expect(phone.contains("Recording pulse"))
        #expect(phone.contains("Finish workout"))
        #expect(!phone.contains("Log sets and finish the workout on your iPhone."))
    }
}
