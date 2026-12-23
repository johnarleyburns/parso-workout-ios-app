import Foundation
import Testing

/// Structural guards for the Cladiron Watch concept screens: Today launcher,
/// Strength hub, Exercises, Find/preview, set card/effort, rest, partner
/// rotation, Lift review, cardio setup/live/controls, heart rate, intervals
/// and yoga. SwiftUI rendering is device-verified; these keep the concept
/// vocabulary, copy, order and rotation controls in the shipped views.
struct WatchCladironConceptGuardTests {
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

    @Test func todayLauncherUsesColouredConceptCardsAndStrengthHub() throws {
        let rows = try watch("WatchHomeChoiceRows.swift")
        #expect(rows.contains("case .strength: return \"dumbbell.fill\""))
        #expect(rows.contains("case .quickCardio: return \"heart.fill\""))
        #expect(rows.contains("WatchTone.accentSoft"))
        #expect(rows.contains("WatchTone.cardioDeep"))
        #expect(rows.contains("WatchTone.intervalsDeep"))
        #expect(rows.contains("showsDisclosure: true"))

        let root = try watch("WatchRootView.swift")
        #expect(root.contains("quickLiftDestination: { AnyView(WatchStrengthHubView()) }"))

        let hub = try watch("WatchStrengthHubView.swift")
        #expect(hub.contains("title: \"Routines\""))
        #expect(hub.contains("title: \"Coach's Pick\""))
        #expect(hub.contains("title: \"Previous\""))
        #expect(hub.contains("title: \"Empty\""))
        #expect(hub.contains("WatchStrengthRoutinesView()"))
        #expect(hub.contains("WatchStrengthView(title: \"Strength\", skipsWarmup: true)"))
        #expect(hub.contains("WatchTone.accentSoft"))
    }

    @Test func exercisesFindAndPreviewFollowTheConcept() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains(".watchScreenTitle(\"Exercises\", showsBack: false)"))
        #expect(home.contains("Text(\"Rep Scheme\")"))
        #expect(home.contains("WatchTitleSubtitleCard("))
        #expect(home.contains("fill: WatchTone.accentSoft"))
        let menu = try watch("WatchAddExerciseMenuView.swift")
        #expect(menu.contains("title: \"Find Exercise\""))
        #expect(menu.contains("title: \"Coach's Pick\""))

        let entry = try watch("WatchAddExercisePicker+Entry.swift")
        #expect(entry.contains("func focusFindEntry()"))
        #expect(entry.contains("isSearchFocused = true"))
        #expect(!entry.contains("findEntryScreen"))

        let results = try watch("WatchAddExercisePicker+Results.swift")
        #expect(results.contains("previewEntry = row.entry"))
        #expect(results.contains("WatchAddExercisePreview("))
        #expect(results.contains("WatchExerciseMuscleText.primary(for: row.entry)"))
        let picker = try watch("WatchAddExercisePicker.swift")
        #expect(picker.contains("WatchExerciseSubtitlePresenter.text(for: $0)"))
        #expect(picker.contains("WatchExerciseFilterSection(filter: $filter"))
        #expect(picker.contains("showingFilters = true"))
        #expect(picker.contains("searchFieldRow"))

        let preview = try watch("WatchAddExerciseSubviews.swift")
        #expect(preview.contains("Text(entry.name.localizedExerciseName)"))
        #expect(preview.contains("WatchExerciseSubtitlePresenter.text(for: entry)"))
        #expect(preview.contains("Label(\"Add\", systemImage: \"plus\")"))
        #expect(preview.contains("WatchPillStyle(kind: .primary)"))
        #expect(preview.contains("WatchExerciseDetailContent(exercise: exercise)"))
    }

    @Test func setCardAndEffortSheetMatchTheConcept() throws {
        let set = try watch("WatchSetKeypadView.swift")
        #expect(set.contains("WatchSetHeaderFormat.progressTitle(card)"))
        #expect(set.contains("watchSet.more"))
        #expect(set.contains("watchSet.details"))
        #expect(set.contains("WatchSetOptionsView("))
        let options = try watch("WatchSetOptionsViews.swift")
        #expect(!options.contains("watchSet.exerciseInfo"))
        #expect(set.contains("watchSet.details"))
        #expect(set.contains("WatchSetActionButtonStyle()"))
        #expect(set.contains("WatchSetActionButtonStyle(fill: WatchTone.confirmation, foreground: .black)"))
        #expect(set.contains("model.currentPerformerIsOwner"))
        #expect(set.contains("WatchTone.accentSoft"))
        #expect(set.contains("WatchTone.cardioDeep"))
        #expect(set.contains("chevron.right"))
        #expect(set.contains("WatchPartnersView(model: model)"))
        #expect(!set.contains("checkmark.square.fill"))

        let rpe = try watch("WatchRPEPickerSheet.swift")
        #expect(rpe.contains("WatchMenuCardButtonStyle"))
        #expect(rpe.contains("WatchTone.accentSoft"))
        #expect(rpe.contains("WatchRPESelection.rowTitle(option, mode: mode)"))
        #expect(rpe.contains("WatchRPESelection.switchMode"))
    }

    @Test func restUsesLinearCountdownAndPartnerHeader() throws {
        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("savedBlock"))
        #expect(rest.contains("restRing"))
        #expect(rest.contains("WatchSetFieldsLayout"))
        #expect(rest.contains("Button(\"+30s\")") || rest.contains("Button(\"Skip\")"))
        #expect(!rest.contains(".frame(width: 72, height: 72)"))
    }

    @Test func partnersScreenOffersReorderAndFirstTurnControls() throws {
        let partners = try watch("WatchPartnersView.swift")
        #expect(partners.contains("model.performerOptionsInRotationOrder"))
        #expect(partners.contains("model.movePerformerAtRotationOffset(offset, by: -1)"))
        #expect(partners.contains("model.movePerformerAtRotationOffset(offset, by: 1)"))
        #expect(partners.contains("isReordering.toggle()"))
        #expect(partners.contains("watchPartners.reorder"))
        #expect(partners.contains("Text(status)"))
        #expect(partners.contains("WatchTitleSubtitleCard(title: \"Done\""))
        #expect(partners.contains("watchPartners.done"))
        #expect(partners.contains("isCurrent ? \"Lifting\""))

        let picker = try watch("WatchStrengthPreviewPickers.swift")
        #expect(picker.contains("Section(\"Starts first\")"))
        #expect(picker.contains("setup.startingLifterName = name"))
        #expect(picker.contains("setup.reorderPartner(name, by: -1)"))
        #expect(picker.contains("watchStrength.partner.first."))
    }

    @Test func liftReviewMatchesTheConceptAndPassesTheStarter() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        #expect(preview.contains("WatchTitleSubtitleCard("))
        #expect(preview.contains("title: \"Rep scheme\""))
        #expect(preview.contains("WatchStrengthPreviewDefaults.partnersValueText"))
        #expect(preview.contains("WatchStrengthPreviewDefaults.startingLifter("))
        #expect(preview.contains("startingPerformerName: startedStartingLifter"))
        #expect(preview.contains("WatchPrimaryStartButton"))
        #expect(preview.contains("navigationTitleText"))

        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains("m.startWithPerformer(named: startingPerformerName)"))
    }

    @Test func cardioSetupLiveAndControlsMatchTheConcept() throws {
        let setup = try watch("WatchCardioSetupView.swift")
        #expect(setup.contains(".watchScreenTitle(ticker: displayName, trailing: {"))
        #expect(setup.contains("WatchCardioModeChooser"))
        #expect(setup.contains("WatchTitleSubtitleCard(title: \"GPS\""))
        #expect(setup.contains("watch.cardio.start"))
        #expect(setup.contains("WatchCardioGoalOptions"))

        let live = try watch("WatchCardioView.swift")
            + (try watch("WatchCardioMetricFaces.swift"))
            + (try watch("WatchCardioDetailFaces.swift"))
        #expect(live.contains("WatchLinearProgressBar(progress: progress, tint: WatchTone.accent)"))
        #expect(live.contains("WatchTone.heart"))
        #expect(live.contains("Text(\"\\(lapCount) laps\")"))
        #expect(live.contains("WatchCardioPlanTarget"))
        #expect(live.contains("initialFace"))

        let controls = try watch("WatchCardioControlsView.swift")
        #expect(controls.contains("iconTint: WatchTone.intervals"))
        #expect(controls.contains("iconTint: WatchTone.heart"))
        #expect(controls.contains("iconTint: WatchTone.cardio"))
        #expect(controls.contains("iconTint: WatchTone.accent"))
        #expect(controls.contains(".watchBodyBold()"))
        #expect(controls.contains("RoundedRectangle(cornerRadius: 20"))
    }

    @Test func heartRatePageShowsZoneSegmentsAndSensor() throws {
        let pages = try watch("WatchStrengthPages.swift")
        let heart = try #require(pages.range(of: "struct WatchHeartPage"))
        let source = String(pages[heart.lowerBound...])
        #expect(source.contains(".watchScreenTitle(\"Heart rate\", showsBack: false)"))
        #expect(source.contains("WatchLiveHeartChart("))
        #expect(source.contains("BPM · Zone"))
        #expect(source.contains("Wrist sensor"))
        #expect(!source.contains("watchManager.effectiveElapsed"))
    }

    @Test func intervalRunnerMatchesTheTabataConcept() throws {
        let interval = try watch("WatchIntervalView.swift")
            + (try watch("WatchIntervalPhaseViews.swift"))
        #expect(interval.contains("private var phaseHeadline: String"))
        #expect(interval.contains("WatchConceptNextPhaseLine"))
        #expect(interval.contains("WatchLinearProgressBar(progress:"))
        #expect(interval.contains("WatchTone.heart"))
        #expect(interval.contains("WatchTone.accent"))
        #expect(interval.contains("titleLine"))
        #expect(interval.contains("watchInterval.next"))
        #expect(interval.contains("WatchIntervalPhaseTimerFace"))
    }

    @Test func yogaPlayerShowsFullCueAndNextPose() throws {
        let yoga = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(yoga.contains("navigationTitleText"))
        #expect(yoga.contains("WatchLinearProgressBar(progress: runner.progress, tint: WatchTone.yoga)"))
        #expect(yoga.contains("WatchConceptBodyText(text: step.cue)"))
        #expect(yoga.contains("WatchConceptNextPoseView(name:"))
        #expect(yoga.contains("private func sideLabel(_ side: String)"))
        #expect(!yoga.contains("lineLimit(2)"))
    }
}
