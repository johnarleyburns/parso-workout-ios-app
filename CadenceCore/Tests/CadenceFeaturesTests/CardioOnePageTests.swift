import Foundation
import Testing
import CadenceCore
import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// The field test of 2026-12-25 afternoon: one start page per workout, the same
/// words and green on phone and Watch, ten seconds to get ready, a route map.
@MainActor
struct CardioOnePageTests {
    private func source(_ path: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    private func watch(_ name: String) throws -> String { try source("Cadence/Cadence Watch App Watch App/\(name)") }
    private func phone(_ name: String) throws -> String { try source("Cadence/Cadence/Features/\(name)") }
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "one-page-\(UUID().uuidString)")! }

    // MARK: Ten seconds

    @Test func theOldFiveSecondsSavedOnAPhoneBecomeTen() throws {
        let store = defaults()
        let five = WorkoutSettings(preWorkoutCountdown: 5)
        store.set(5, forKey: "settings.preWorkoutCountdown")
        for key in ["lastStrengthSettings", "lastCardioSettings", "lastIntervalSettings"] {
            store.set(try JSONEncoder().encode(five), forKey: "settings.\(key)")
        }
        let settings = AppSettings(defaults: store)
        #expect(settings.preWorkoutCountdown == 10)
        #expect(settings.lastStrengthSettings.preWorkoutCountdown == 10)
        #expect(settings.lastCardioSettings.preWorkoutCountdown == 10)
        #expect(settings.lastIntervalSettings.preWorkoutCountdown == 10)
        // Saved, not only shown.
        #expect(AppSettings(defaults: store).preWorkoutCountdown == 10)
    }

    @Test func aShorterTimeChosenLaterAndOffAreKept() {
        let store = defaults()
        AppSettings(defaults: store).preWorkoutCountdown = 5
        #expect(AppSettings(defaults: store).preWorkoutCountdown == 5)
        let off = defaults()
        off.set(0, forKey: "settings.preWorkoutCountdown")
        #expect(AppSettings(defaults: off).preWorkoutCountdown == 0)
    }

    /// Each start page used to keep its own copy and write it back over the setting.
    @Test func everyStartPageReadsTheOneCountdownSetting() throws {
        for name in ["Cardio/TimerCardioSetupView.swift", "Cardio/CardioGoalSheet.swift",
                     "Intervals/IntervalSetupView.swift", "Home/WorkoutPlanEditor.swift"] {
            let page = try phone(name)
            #expect(page.contains("preWorkoutCountdown = settings.preWorkoutCountdown"), "\(name)")
            #expect(!page.contains("        preWorkoutCountdown = ws.preWorkoutCountdown"), "\(name)")
        }
    }

    @Test func intervalsAndSwimsGetReadyLikeEverythingElse() throws {
        for name in ["Intervals/IntervalView.swift", "Cardio/SwimRecordView.swift", "Cardio/OutdoorCardioView.swift",
                     "Cardio/RecordCardioView.swift", "Cardio/RaceRecordView.swift"] {
            let recorder = try phone(name)
            #expect(recorder.contains("PreWorkoutCountdownView("), "\(name)")
            #expect(recorder.contains("seconds: settings.preWorkoutCountdown"), "\(name)")
        }
    }

    // MARK: Phone start page

    @Test func modeAndPlaceAreTheSameGreenControl() throws {
        #expect(try phone("Cardio/CardioModeSelectionView.swift").contains("CardioSegmentedChoice("))
        #expect(try phone("Cardio/CardioPlaceAndGoalView.swift").contains("CardioSegmentedChoice("))
        let control = try phone("Cardio/CardioSegmentedChoice.swift")
        #expect(control.contains("minHeight: Self.height"))
        #expect(control.contains("Capsule().fill(CadenceTheme.accent)"))
    }

    @Test func cardioPagesHaveNoPinkButtons() throws {
        for name in ["TimerCardioSetupView", "CardioGoalSheet", "CardioPlaceAndGoalView", "CardioModeSelectionView",
                     "CardioSegmentedChoice", "CardioStartViews", "RaceSetupView", "SwimRecordView", "RaceRecordView",
                     "IntervalChangeView"] {
            #expect(try !phone("Cardio/\(name).swift").contains("CadenceTheme.cardio"), "\(name)")
        }
    }

    @Test func aSwimHasOneStartPage() throws {
        #expect(try phone("Cardio/CardioPlaceAndGoalView.swift").contains("SwimLapGoalRow()"))
        #expect(try phone("Cardio/TimerCardioSetupView.swift").contains("entry: .ready"))
        #expect(try phone("Home/HomeView+CardioStart.swift").contains("swimEntry = .ready"))
    }

    // MARK: Watch start page

    @Test func theLastModeIsRemembered() {
        let store = defaults()
        #expect(AppSettings(defaults: store).lastCardioMode == .steady)
        AppSettings(defaults: store).lastCardioMode = .intervals
        #expect(AppSettings(defaults: store).lastCardioMode == .intervals)
    }

    @Test func watchCardioHasOnePageBeforeTheWorkout() throws {
        let setup = try watch("WatchCardioSetupView.swift")
        #expect(setup.contains("enum Stage { case setup, protocols }"))
        #expect(setup.contains("watchSettings.lastCardioMode"))
        let page = try watch("WatchCardioSetupView+Page.swift")
        #expect(page.contains("watchSettings.lastCardioMode = picked"))
        #expect(page.contains("start(mode: mode)"))
    }

    @Test func aTriathlonIsAlwaysSteady() throws {
        for page in [try watch("WatchRaceViews.swift"), try phone("Cardio/RaceSetupView.swift")] {
            #expect(!page.contains("CardioModePicker"))
            #expect(!page.contains("CardioModeCompactPicker"))
            #expect(!page.contains(".intervals"))
        }
    }

    /// A triathlon goes through the heart rate page every other workout uses.
    @Test func aTriathlonUsesTheExistingHeartRatePage() throws {
        let setup = try phone("Cardio/RaceSetupView.swift")
        #expect(!setup.contains("HRConnectView"))
        #expect(!setup.contains("race.heartRate"))
        #expect(try phone("Home/HomeView+Dashboard.swift").contains("begin(.race($0))"))
        #expect(try phone("Home/HomeView+Launch.swift").contains("if case .race = kind { launch(kind); return }"))
    }

    @Test func watchStartIsPartOfThePage() throws {
        #expect(try !watch("WatchCardioSetupView+Page.swift").contains("safeAreaInset"))
    }

    // MARK: Watch map

    @Test func theMapIsTheNextFaceAfterTheNumbersOutdoors() throws {
        let steady = try watch("WatchCardioSessionView.swift")
        #expect(steady.contains("spec.usesGPS ? [.controls, .metrics, .map, .heart] : [.controls, .metrics, .heart]"))
        let intervals = try watch("WatchIntervalView.swift")
        #expect(intervals.contains("usesGPS ? [.controls, .main, .map, .heart] : [.controls, .main, .heart]"))
        let map = try watch("WatchRoutePage.swift")
        #expect(map.contains("interactionModes: []"))
        #expect(map.contains(".ignoresSafeArea()"))
    }

    @Test func theRouteFrameHoldsTheWholeRoute() throws {
        let fixes = (0..<50).map {
            LocationFix(t: Double($0), lat: 30 + Double($0) * 0.0004, lon: -97 - Double($0) * 0.0003,
                        elevation: 0, horizontalAccuracy: 5)
        }
        let frame = try #require(LiveRoute.frame(around: fixes, current: nil))
        for fix in fixes {
            #expect(abs(fix.lat - frame.latitude) <= frame.latitudeSpan / 2)
            #expect(abs(fix.lon - frame.longitude) <= frame.longitudeSpan / 2)
        }
        #expect(LiveRoute.frame(around: [LocationFix](), current: nil) == nil)
    }

    // MARK: Website

    @Test func theEveryScreenListsAreGone() throws {
        let page = try source("docs/index.html")
        #expect(!page.contains("full-interface"))
        #expect(!page.contains("/full/"))
    }

    // MARK: Every language

    /// A literal given to a String parameter is never looked up: "Today" and every
    /// Watch card stayed English. A literal can now only be a localized key.
    @Test func watchTitlesAreTranslated() throws {
        #expect(try watch("WatchPageChrome.swift")
            .contains("func watchScreenTitle(verbatim title: String,"))
        #expect(try source("scripts/check-localization-coverage.sh").contains("check-literal-localization.py"))
        #expect(try watch("WatchCardioSetupView+Page.swift")
            .contains("String(localized: \"\\(selectedOption.plan.workRounds) rounds\")"))
    }

    @Test func theMainMuscleIsReadable() throws {
        let page = try phone("Train/ExerciseDetailView.swift")
        #expect(page.contains(".foregroundStyle(main ? CadenceTheme.onStrength : CadenceTheme.textPrimary)"))
    }
}
