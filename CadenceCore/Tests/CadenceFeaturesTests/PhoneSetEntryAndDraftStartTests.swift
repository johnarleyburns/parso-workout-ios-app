import Foundation
import Testing
import CadencePhoneFeatures
import CadenceWorkoutFeatures

/// Field-test fixes for the set-entry path and Find-tab draft starts.
struct PhoneSetEntryAndDraftStartTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func findDraftStartInheritsTheUsersWarmupSetting() {
        let draft = EditablePlan(warmupMinutes: 0, cooldownMinutes: 0,
                                 exercises: [EditableExercise(name: "Squat",
                                                              sets: [EditableSet(targetReps: 5, targetWeight: nil)],
                                                              notes: "")])
        let started = PlanningDraftStartPresentation.planForStart(draft, settingsWarmupMinutes: 7)
        #expect(started.warmupMinutes == 7)
        #expect(started.exercises == draft.exercises)

        let explicit = EditablePlan(warmupMinutes: 3, cooldownMinutes: 0, exercises: [])
        #expect(PlanningDraftStartPresentation.planForStart(explicit, settingsWarmupMinutes: 7)
                    .warmupMinutes == 3)
    }

    @Test func draftStartUsesTheSharedWarmupPlan() throws {
        let draft = try source("Cadence/Cadence/Features/Plan/WorkoutDraftView.swift")
        #expect(draft.contains("PlanningDraftStartPresentation.planForStart"))
        #expect(draft.contains("settings.warmupMinutes"))
    }

    @Test func setEditorSheetIsShorterThanTheOldNearFullHeightDetent() {
        let tallPhone = SetEditorSheetMetrics.preferredHeight(maxDetent: 844)
        #expect(tallPhone >= 500)
        #expect(tallPhone <= 570)
        #expect(abs(tallPhone - 540.16) < 0.01)
        #expect(SetEditorSheetMetrics.preferredHeight(maxDetent: 200) == 420)
        #expect(SetEditorSheetMetrics.preferredHeight(maxDetent: 2_000) == 600)
    }

    @Test func partnerSetEditorDetentIsTaller() {
        let solo = SetEditorSheetMetrics.preferredHeight(maxDetent: 844)
        let partner = SetEditorSheetMetrics.preferredHeight(
            maxDetent: 844, extra: SetEditorSheetMetrics.partnerExtraHeight)
        #expect(partner > solo)
        #expect(partner <= 844)
    }

    @Test func setEditorDetentUsesTheSharedHeightMetric() throws {
        let shared = try source("Cadence/Cadence/Features/Train/SessionViewShared.swift")
        #expect(shared.contains("SetEditorSheetMetrics.preferredHeight(maxDetent: context.maxDetentValue)"))
    }

    /// The first "+" used to block on several redundant SwiftData history scans
    /// before the sheet could appear. The async render cache owns all history; the
    /// editor must never synchronously fall back to a repository scan.
    @Test func setEditorUsesTheRenderCacheBeforeScanningHistoryAgain() throws {
        let defaults = try source("Cadence/Cadence/Features/Train/SessionView+SetDefaults.swift")
        #expect(defaults.contains("pc?.priorSamples"))
        #expect(!defaults.contains("WorkoutRepository.repLadderHistory"))
        #expect(!defaults.contains("WorkoutRepository.firstWorkingSetWeight"))
        #expect(!defaults.contains("WorkoutRepository.lastWorkingSet"))
        #expect(!defaults.contains("WorkoutRepository.lastTimeSets"))
    }

    @Test func openingTheFirstSetDoesNotPresentASecondSheet() throws {
        let state = try source("Cadence/Cadence/Features/Train/SessionView+State.swift")
        #expect(!state.contains("showDumbbellInfo = true"))
        #expect(!state.contains("showKettlebellInfo = true"))
    }

    @Test func recentPillsUseThePastFourteenDaysAlphabetically() throws {
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift")
        #expect(rendering.contains("value: -14"))
        #expect(rendering.contains("WorkoutRepository.sessions(since: recentCutoff"))
        let model = try source("CadenceCore/Sources/CadenceWorkoutFeatures/SessionViewModel.swift")
        #expect(model.contains("localizedCaseInsensitiveCompare"))
        let builder = try source("Cadence/Cadence/Features/Train/SessionView+NextUp.swift")
        #expect(builder.contains("recentExerciseNames"))
    }

    @Test func partnerSetEditorHasItsOwnHeaderAndTallerSheet() throws {
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
        let panels = try source("Cadence/Cadence/Features/Train/InlineSetEditorView+Panels.swift")
        let combined = editor + panels
        #expect(combined.contains("Who did this set?"))
        #expect(combined.contains("SetEditorPartnerSheetDetent.self"))
        #expect(editor.components(separatedBy: "scaledSystemFont(32").count - 1 >= 2)
        #expect(!editor.contains("scaledSystemFont(40"))
        #expect(!editor.contains("scaledSystemFont(42"))
    }

    @Test func everyPhoneFinishReturnsToHome() throws {
        let root = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(root.contains("selection = .home"))
        for path in ["Cadence/Cadence/Features/Intervals/IntervalView.swift",
                     "Cadence/Cadence/Features/Cardio/RecordCardioView.swift",
                     "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift",
                     "Cadence/Cadence/Features/Cardio/SwimRecordView.swift"] {
            let source = try source(path)
            #expect(source.contains("rootTabSelection.wrappedValue = .home"), "\(path) must return Home")
        }
    }

    @Test func phoneHIITSubtitleComesFromTheSharedTotal() throws {
        let setup = try source("Cadence/Cadence/Features/Intervals/IntervalSetupView.swift")
        #expect(setup.contains("HIITProtocol.tabata.subtitle"))
        #expect(setup.contains("HIITProtocol.norwegian4x4.subtitle"))
        #expect(setup.contains("HIITProtocol.tenTwentyThirty.subtitle"))
        #expect(setup.contains("customSubtitle"))
        let watchSetup = try source("Cadence/Cadence Watch App Watch App/WatchIntervalSetupView.swift")
        #expect(watchSetup.contains("model.hiitProtocol.subtitle"))
    }
}
