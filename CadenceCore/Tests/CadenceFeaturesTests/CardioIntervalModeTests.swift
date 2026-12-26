import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cardio interval mode lives under every cardio type. HIIT is no longer a
/// top-level workout. These tests pin the mode model, the shared protocol
/// catalog, the last-used fallback, and the list exclusions that keep HIIT from
/// reappearing on the phone or Watch.
struct CardioIntervalModeTests {

    @Test func cardioOffersSteadyStateAndIntervalsWithSteadyAsTheDefault() {
        #expect(CardioTrainingMode.allCases == [.steady, .intervals])
        #expect(CardioTrainingMode.defaultMode == .steady)
        #expect(CardioTrainingMode.steady.title == "Steady state")
        #expect(CardioTrainingMode.intervals.title == "Intervals")
        #expect(WorkoutConfigurationSpec(for: "run").trainingMode == .steady)
        #expect(WorkoutConfigurationSpec(for: "run").intervalProtocolID == nil)
    }

    @Test func intervalModeStartsWithTabataWhenNothingWasUsedBefore() {
        let selection = CardioIntervalSelection(storedID: nil)
        #expect(selection.protocolID == "tabata")
        #expect(selection.option.title == "Tabata")
        #expect(selection.plan.name == "Tabata")
    }

    @Test func intervalModeRestoresTheUsersLastProtocol() {
        let selection = CardioIntervalSelection(storedID: "norwegian4x4")
        #expect(selection.protocolID == "norwegian4x4")
        #expect(selection.option.title == "Norwegian 4×4")
        #expect(selection.plan.workRounds == 4)
    }

    @Test func unknownOrRetiredProtocolFallsBackToTabata() {
        for id in ["", "retired-protocol", "TABATA", "boxing"] {
            #expect(CardioIntervalSelection(storedID: id).protocolID == "tabata",
                    "\(id) must fall back to Tabata")
        }
    }

    @Test func selectingAnIntervalUpdatesThePlanAndPersistsLastUsed() {
        let defaults = InMemoryDefaultsStore()
        let settings = AppSettings(storage: defaults)
        var selection = settings.cardioIntervalSelection
        #expect(selection.protocolID == "tabata")

        selection.select("sit")
        settings.cardioIntervalSelection = selection
        #expect(selection.plan.name == "SIT (Wingate)")
        #expect(selection.plan.workRounds == 4)

        let restored = AppSettings(storage: defaults)
        #expect(restored.lastIntervalProtocolID == "sit")
        #expect(restored.cardioIntervalSelection.protocolID == "sit")
    }

    @Test func intervalCatalogListsEveryDocumentedProtocolWithShapeTimeAndDetails() {
        let all = IntervalProtocolCatalog.all
        #expect(all.count == 7)
        #expect(all.map(\.id) == ["tabata", "norwegian4x4", "gibala", "sit",
                                  "tenTwentyThirty", "rehit", "gillen"])
        #expect(all.first?.id == IntervalProtocolCatalog.fallbackID)
        for option in all {
            #expect(!option.title.isEmpty)
            #expect(!option.subtitle.isEmpty)
            #expect(option.subtitle.contains("min"))
            #expect(!option.detail.isEmpty)
            #expect(!option.citationIDs.isEmpty)
            #expect(option.plan.workRounds > 0)
            #expect(option.totalMinutes > 0)
        }
    }

    @Test func catalogLookupIsDeterministicForAnyStoredValue() {
        for option in IntervalProtocolCatalog.all {
            #expect(IntervalProtocolCatalog.option(id: option.id).id == option.id)
        }
        #expect(IntervalProtocolCatalog.option(id: nil).id == "tabata")
        #expect(IntervalProtocolCatalog.option(id: "nope").id == "tabata")
    }

    @Test func hiitIsNotATopLevelCardioChoiceOnPhoneOrWatch() {
        #expect(!HomeWorkoutStartChoice.allChoices.contains(.cardio(.hiit)))
        #expect(!HomeWorkoutStartChoice.cardioChoices.contains(.cardio(.hiit)))
        #expect(!HomeStartList.moreChoices().contains(.cardio(.hiit)))
        #expect(!HomeStartList.recentChoices(recentCardio: [.hiit]).contains(.cardio(.hiit)))
        #expect(WorkoutType.selectableCardio == WorkoutType.allCases.filter {
            $0 != .weights && $0 != .hiit && $0 != .other
        })
        let watch = WatchHomeWorkoutSelection()
        #expect(!watch.choices.contains(.cardio(.hiit)))
        #expect(!watch.choices.contains(.cardio(.weights)))
        #expect(watch.choices.contains(.cardio(.walk)))
        #expect(watch.choices.contains(.cardio(.swim)))
    }

    @Test func everyConcreteCardioTypeStillSupportsIntervals() {
        // The interval choice is a mode, not a workout type, so every cardio
        // modality — including walking, swimming, boxing and Other — is present
        // in the selectable catalog and can hold an interval selection.
        let selectable = Set(HomeWorkoutStartChoice.cardioChoices.compactMap { choice -> CardioType? in
            if case .cardio(let type) = choice { return type.cardioType }
            return nil
        })
        for type in CardioType.allCases where type != .hiit {
            #expect(selectable.contains(type), "\(type) must remain a cardio choice")
        }
        let selection = CardioIntervalSelection(storedID: "tabata")
        #expect(selection.plan.workRounds == 8)
    }

    @Test func watchSyncedLastIntervalSurvivesTheContextRoundTrip() {
        let prefs = WatchSync.Preferences(intervalProtocolID: "gibala")
        let context = WatchSync.Preferences.contextDict(prefs)
        #expect(context[WatchSync.Key.intervalProtocolID] as? String == "gibala")
        let restored = WatchSync.Preferences().applying(context: context)
        #expect(restored.intervalProtocolID == "gibala")
        #expect(WatchSync.Preferences().applying(context: [:]).intervalProtocolID == nil)
        #expect(WatchSync.Preferences().applying(context: [
            WatchSync.Key.intervalProtocolID: "not-a-protocol"
        ]).intervalProtocolID == nil)
    }

    // MARK: - Surface coverage

    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func everyPhoneCardioSetupOffersSteadyStateOrIntervals() throws {
        for path in [
            "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift",
            "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift",
            "Cadence/Cadence/Features/Cardio/SwimRecordView.swift",
            "Cadence/Cadence/Features/Cardio/CardioLogViews.swift",
        ] {
            let text = try source(path)
            #expect(text.contains("CardioMode"), "\(path) must offer Steady State / Intervals")
        }
        let heartRate = try source("Cadence/Cadence/Features/Shared/HeartRateStartSection.swift")
        #expect(!heartRate.contains("CardioMode"), "The heart rate section only does heart rate")
        let picker = try source("Cadence/Cadence/Features/Cardio/CardioModeSelectionView.swift")
        #expect(picker.contains("IntervalPickerView"))
        #expect(picker.contains("lastIntervalProtocolID"))
        #expect(!picker.contains("Change…"))
        #expect(picker.contains("chevron.right"))
        #expect(picker.contains("IntervalProtocolCatalog.all"))

        let start = try source("Cadence/Cadence/Features/Home/HomeView+CardioStart.swift")
        #expect(start.contains("saveType: type"))
        #expect(start.contains("usesGPS"))
    }

    @Test func changingTheIntervalClosesOnlyThePickerSheet() throws {
        let picker = try source("Cadence/Cadence/Features/Cardio/CardioModeSelectionView.swift")
        // Both selecting and cancelling must close the picker through the
        // presenting view's own binding.
        #expect(picker.components(separatedBy: "showingPicker = false").count - 1 >= 2,
                "Choosing or cancelling an interval must close the picker's own sheet")

        let intervalPicker = picker.components(separatedBy: "struct IntervalPickerView").last ?? ""
        #expect(!intervalPicker.contains("@Environment(\\.dismiss)"),
                "The nested picker must not use environment dismiss")
        #expect(!intervalPicker.contains("dismiss()"),
                "Selecting an interval must not dismiss the whole cardio setup sheet")
    }

    @Test func everyWatchCardioSetupOffersSteadyStateOrIntervals() throws {
        let setup = try source("Cadence/Cadence Watch App Watch App/WatchCardioSetupView.swift")
        let modes = try source("Cadence/Cadence Watch App Watch App/WatchCardioModeViews.swift")
        #expect(try source("Cadence/Cadence Watch App Watch App/WatchCardioSetupView+Page.swift").contains("WatchCardioModePicker("))
        #expect(setup.contains("IntervalProtocolCatalog.all"))
        #expect(setup.contains("trainingMode: mode"))
        #expect(setup.contains("lastIntervalProtocolID"))
        #expect(modes.contains("Steady state"))
        #expect(modes.contains("Intervals"))

        let root = try source("Cadence/Cadence Watch App Watch App/WatchRootView+CardioStart.swift")
        #expect(root.contains("spec.trainingMode == .intervals"))
        #expect(root.contains("IntervalProtocolCatalog.option"))

        let interval = try source("Cadence/Cadence Watch App Watch App/WatchIntervalView.swift")
            + (try source("Cadence/Cadence Watch App Watch App/WatchIntervalSummaryView.swift"))
            + (try source("Cadence/Cadence Watch App Watch App/WatchIntervalPhaseViews.swift"))
        #expect(interval.contains("spec: spec"))
        #expect(interval.contains("enqueueCardioCompletion(type: type"))
        #expect(interval.contains("watchInterval.distance"))
    }

    @Test func gpsIntervalsKeepTheMapAndRouteRecording() throws {
        let view = try source("Cadence/Cadence/Features/Intervals/IntervalView.swift")
        #expect(view.contains("usesGPS"))
        #expect(view.contains("CardioRecorder"))
        #expect(view.contains("IntervalRoutePanel"))
        let finish = try source("Cadence/Cadence/Features/Intervals/IntervalView+Session.swift")
        #expect(finish.contains("recorded?.route"))
        #expect(finish.contains("recorded?.distanceMeters"))
        #expect(finish.contains("intervalSummary: interval"))
    }
}
