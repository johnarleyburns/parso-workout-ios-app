import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Structural guards for the 2026-12-18 set entry, rest, active-workout
/// toolbar and partner-order field-test requirements (E1–E7, R1–R2, A1–A5).
struct WatchSetEntryFieldTest20261218Tests {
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

    @Test func setEntryScrollsWithToolbarCounter() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(keypad.contains("ScrollView"))
        #expect(!keypad.contains("ViewThatFits"))
        #expect(!keypad.contains("isCompact"))
        #expect(keypad.contains(".watchScreenTitle(WatchSetHeaderFormat.progressTitle(card), showsBack: false)"))
        #expect(!keypad.contains("WatchSetProgressLabel(card: card)"))

        let headerStart = try #require(keypad.range(of: "private func header(_ card: WatchSetCardState)"))
        let headerEnd = try #require(keypad.range(of: "private func titleRow",
                                                   range: headerStart.upperBound..<keypad.endIndex))
        let header = String(keypad[headerStart.lowerBound..<headerEnd.lowerBound])
        #expect(header.contains("titleRow(card)"))
        #expect(header.contains("watchSet.lastTime"))
        #expect(!header.contains("watchSet.rpe"))
        #expect(!header.contains("WatchSetProgressLabel"))

        let titleStart = try #require(keypad.range(of: "private func titleRow"))
        let titleEnd = try #require(keypad.range(of: "private var currentSetType",
                                                  range: titleStart.upperBound..<keypad.endIndex))
        let titleRow = String(keypad[titleStart.lowerBound..<titleEnd.lowerBound])
        #expect(titleRow.contains("Text(card.exerciseName.localizedExerciseName)"))
        #expect(titleRow.contains(".watchBodyBold()"))
        #expect(!titleRow.contains(".watchTitle()"))
        #expect(!titleRow.contains("moreButton"))
        #expect(titleRow.contains("lifter.count <= 10"))

        #expect(!keypad.contains("private var moreButton"))
        #expect(keypad.contains("WatchSetEffortModeRow("))
        #expect(keypad.contains("if model.showsEffort"))
        #expect(keypad.contains("WatchSetFullWidthRowButton(title: \"Details\""))
        #expect(keypad.contains("identifier: \"watchSet.details\""))
        #expect(keypad.contains("WatchSetFullWidthRowButton(title: \"More\""))
        #expect(keypad.contains("identifier: \"watchSet.more\""))

        let headerParts = try watch("WatchSetHeaderParts.swift")
        #expect(headerParts.contains("return \"Set \\(current)/\\(total)\""))
        #expect(!headerParts.contains("Set \\(current)/\\(total) ›"))
    }

    @Test func restScrollsAndUsesSingleCheckmarkAndEditLastSet() throws {
        let rest = try watch("WatchRestView.swift")
        #expect(rest.contains("ScrollView"))
        #expect(!rest.contains("ViewThatFits"))
        #expect(rest.contains(".watchScreenTitle(nextExerciseTitle, showsBack: false)"))
        #expect(!rest.contains("Text(nextExerciseTitle)"))
        #expect(rest.contains("Text(\"Saved\")"))
        #expect(rest.contains("restRing"))
        #expect(!rest.contains("WatchSetFieldsLayout"))
        #expect(!rest.contains("+30s"))
        #expect(!rest.contains("watchRest.skip"))
        #expect(rest.contains("Text(\"Edit Last Set\")"))
        #expect(rest.contains("watchRest.nextSet"))
    }

    @Test func activeWorkoutTitlesLiveInTheTopLeftToolbar() throws {
        let strength = try watch("WatchStrengthView.swift")
        #expect(!strength.contains(".toolbar(.hidden, for: .navigationBar)"))
        #expect(strength.contains("Every page supplies its own leading toolbar title"))

        let pages = try watch("WatchStrengthPages.swift")
        let controls = try #require(pages.range(of: "struct WatchStrengthControlsPage"))
        let heart = try #require(pages.range(of: "struct WatchHeartPage"))
        let controlsSource = String(pages[controls.lowerBound..<heart.lowerBound])
        let heartSource = String(pages[heart.lowerBound...])
        #expect(controlsSource.contains("private var pageTitle: String"))
        #expect(controlsSource.contains(".watchScreenTitle(pageTitle, showsBack: false)"))
        #expect(!controlsSource.contains("Text(watchManager.isPaused ? \"Paused\" : \"Controls\")"))
        #expect(heartSource.contains(".watchScreenTitle(\"Heart rate\", showsBack: false)"))
        #expect(!heartSource.contains("Text(\"Heart rate\")"))
        #expect(!heartSource.contains(".padding(.vertical, 4)"))

        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains(".watchScreenTitle(\"Exercises\", showsBack: false)"))
        #expect(!home.contains("Text(\"Exercises\")"))

        let partners = try watch("WatchPartnersView.swift")
        #expect(partners.contains(".watchScreenTitle(\"Partners\", showsBack: false)"))

        let add = try watch("WatchAddExercisePicker.swift")
        #expect(!add.contains("private var pageHeader"))
        #expect(!add.contains("WatchPageHeader"))
        #expect(add.contains(".watchScreenTitle(pageTitleText, showsBack: false)"))
        #expect(add.contains("watchAddExercise.filters"))
        #expect(!add.contains("trailing: {"))
        #expect(!add.contains("ToolbarItem(placement: .topBarTrailing)"))
        let addResults = try watch("WatchAddExercisePicker+Results.swift")
        #expect(addResults.contains("showsInlineHeader: false"))
        let addSubviews = try watch("WatchAddExerciseSubviews.swift")
        #expect(addSubviews.contains("if showsInlineHeader { header }"))

        let cardioControls = try watch("WatchCardioControlsView.swift")
        #expect(cardioControls.contains(".watchScreenTitle(\"Controls\", showsBack: false)"))
        #expect(!cardioControls.contains("WatchPageHeader"))

        let interval = try watch("WatchIntervalPhaseViews.swift")
        #expect(interval.contains(".watchScreenTitle(\"Controls\", showsBack: false)"))
        #expect(!interval.contains("WatchPageHeader"))

        let starting = try watch("WatchCardioStartingView.swift")
        #expect(starting.contains(".watchScreenTitle(ticker: sport, showsBack: false)"))
        let cardioLive = try watch("WatchCardioView.swift")
        #expect(cardioLive.contains(".watchScreenTitle(ticker: faceTitle, showsBack: false)"))
        #expect(!cardioLive.contains("Text(faceTitle)"))
        #expect(interval.contains(".watchScreenTitle(ticker: titleLine, showsBack: false)"))
        #expect(!interval.contains("Text(titleLine)"))
        #expect(interval.contains(".watchScreenTitle(ticker: pageTitle, showsBack: false)"))

        let failure = try watch("WatchSetFailureViews.swift")
        #expect(failure.contains(".watchScreenTitle(\"Not saved\", showsBack: false)"))
        #expect(!failure.contains("Text(\"Not saved\")"))

        let cardioSession = try watch("WatchCardioSessionView.swift")
        #expect(cardioSession.contains("NavigationStack {"))
        let intervalSession = try watch("WatchIntervalView.swift")
        #expect(intervalSession.contains("NavigationStack {"))
    }

    @Test func effortPickerSwitchesBetweenRIRAndRPEWithCorrectMeanings() throws {
        var mode: WatchEffortMode = .rpe
        var value: Double? = 8
        WatchRPESelection.apply(8, mode: mode, value: &value)
        #expect(value == 8)
        WatchRPESelection.switchMode(.rir, mode: &mode, value: &value)
        #expect(mode == .rir)
        #expect(value == 2)
        #expect(mode.rpeValue(from: value) == 8)
        #expect(WatchRPESelection.rowTitle(2, mode: .rir) == "RIR 2")
        #expect(WatchRPESelection.rowSubtitle(2, mode: .rir) == "RPE 8")
        #expect(WatchRPESelection.rowTitle(8, mode: .rpe) == "RPE 8")
        #expect(WatchRPESelection.rowSubtitle(8, mode: .rpe) == "2 reps left")
        WatchRPESelection.switchMode(.rpe, mode: &mode, value: &value)
        #expect(mode == .rpe)
        #expect(value == 8)
        WatchRPESelection.apply(nil, mode: mode, value: &value)
        #expect(value == nil)
        #expect(mode == .rpe)

        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(keypad.contains("WatchRPEPickerSheet(mode: $bindableModel.effortMode,"))
        #expect(keypad.contains("value: $bindableModel.effortValue)"))
        let picker = try watch("WatchRPEPickerSheet.swift")
        #expect(picker.contains("watchEffort.mode.\\(option.rawValue)"))
        #expect(picker.contains("WatchRPESelection.switchMode"))
        #expect(picker.contains("WatchRPESelection.rowTitle(option, mode: mode)"))
        #expect(picker.contains("WatchRPESelection.rowSubtitle(option, mode: mode)"))
        let options = try watch("WatchSetOptionsViews.swift")
        #expect(options.contains("String(localized: \"RPE / RIR\")"))
        #expect(!options.contains("watchSet.exerciseInfo"))
    }

    @Test func doubleTapOpensFullFaceScrollableNumericKeypad() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        #expect(keypad.contains("@State private var directEntry: WatchSetDirectEntry?"))
        #expect(keypad.contains(".sheet(item: $directEntry)"))
        #expect(keypad.contains("WatchSetNumericEntrySheet("))
        #expect(keypad.contains("onDoubleTapWeight: { directEntry = .weight }"))
        #expect(keypad.contains("onDoubleTapReps: { directEntry = .reps }"))
        #expect(keypad.contains("private func applyDirectEntry"))
        #expect(keypad.contains("WatchSetEntryPolicy.clampedWeight"))
        #expect(keypad.contains("WatchSetEntryPolicy.clampedReps"))

        let fields = try watch("WatchSetFieldsView.swift")
        #expect(fields.contains("onDoubleTap: onDoubleTapWeight"))
        #expect(fields.contains("onDoubleTap: onDoubleTapReps"))
        let components = try watch("WatchKitComponents.swift")
        #expect(components.contains("simultaneousGesture(TapGesture(count: 2)"))
        #expect(components.contains("onDoubleTap?()"))

        let sheet = try watch("WatchSetDirectEntryViews.swift")
        #expect(sheet.contains("struct WatchSetNumericEntrySheet: View"))
        #expect(sheet.contains("ScrollView"))
        #expect(sheet.contains("watchDirectEntry.keypad"))
        #expect(sheet.contains("watchDirectEntry.done"))
        #expect(sheet.contains("[\"1\", \"2\", \"3\"]"))
        #expect(sheet.contains("WatchKeypadKeyStyle"))
        #expect(sheet.contains(".watchScreenTitle(target.title, showsBack: false)"))
        #expect(sheet.contains("watchDirectEntry.done"))
        #expect(sheet.contains(".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)"))
    }

    @Test func partnersHaveOnlyOneDoneAndNoPersistentReorderControls() throws {
        let partners = try watch("WatchPartnersView.swift")
        #expect(!partners.contains("isReordering"))
        #expect(!partners.contains("watchPartners.reorder"))
        #expect(!partners.contains("Done reordering"))
        #expect(!partners.contains("movePerformerAtRotationOffset"))
        #expect(partners.contains("model.selectPerformer(at: option.index)"))
        #expect(partners.contains("isCurrent ? \"Lifting\""))
        #expect(partners.contains("WatchTitleSubtitleCard(title: \"Done\", showsChevron: true)"))
        #expect(partners.components(separatedBy: "\"Done\"").count - 1 == 1)
        #expect(partners.contains(".watchScreenTitle(\"Partners\", showsBack: false)"))
        #expect(!partners.contains("WatchBackButton"))
    }
}
