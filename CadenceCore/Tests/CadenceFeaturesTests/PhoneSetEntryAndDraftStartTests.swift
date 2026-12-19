import Foundation
import Testing
import CadencePhoneFeatures
import CadenceWorkoutFeatures

/// Field-test fixes for the set-entry path and Find-tab routine start hand-off.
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

    @Test func routineStartHandsOffWithoutADraft() throws {
        let routes = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Routines.swift")
        #expect(routes.contains("cadenceStartRoutinePlan"))
        #expect(!routes.contains("cadenceStartPlanningDraft"))
        #expect(!routes.contains("PlanningDraft"))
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
        let refresh = try source("Cadence/Cadence/Features/Train/SessionView+Refresh.swift")
        #expect(refresh.contains("value: -14"))
        #expect(refresh.contains("WorkoutRepository.sessions(since: recentCutoff"))
        let model = try source("CadenceCore/Sources/CadenceWorkoutFeatures/SessionViewModel.swift")
        #expect(model.contains("localizedCaseInsensitiveCompare"))
        let builder = try source("Cadence/Cadence/Features/Train/SessionView+AddExercise.swift")
        #expect(builder.contains("recentExerciseNames"))
    }

    @Test func partnerSetEditorHasItsOwnHeaderAndTallerSheet() throws {
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
            + (try source("Cadence/Cadence/Features/Train/InlineSetEditorView+Weight.swift"))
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

    @Test func setEditorSheetIsDrivenByItsPresentationPayload() throws {
        let state = try source("Cadence/Cadence/Features/Train/SessionView+State.swift")
        #expect(state.contains("SetEditorPresentation(id:"))
        #expect(state.contains("editorConfig(for: exercise"))
        #expect(!state.contains("setEditorRoute"))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains(".sheet(item: $setEditorPresentation"))
        #expect(rendering.contains("setEditorSheet(presentation)"))
        let support = try source("Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift")
        #expect(support.contains("func setEditorSheet(_ presentation: SetEditorPresentation)"))
        #expect(!support.contains("AnyView(Color.clear)"))
        #expect(!support.contains("inlineEditorConfig()"))
    }

    @Test func firstSetEditorPathHasNoMainActorRepositoryFetch() throws {
        let state = try source("Cadence/Cadence/Features/Train/SessionView+State.swift")
        let editorStart = try #require(state.range(of: "func openInlineEditor"))
        let editorEnd = try #require(state.range(of: "func recordInlineSet"))
        let editorChunk = String(state[editorStart.lowerBound..<editorEnd.lowerBound])
        #expect(!editorChunk.contains("WorkoutRepository"))
        let defaults = try source("Cadence/Cadence/Features/Train/SessionView+SetDefaults.swift")
        #expect(defaults.contains("sessionSets: [SetEntry]"))
        #expect(defaults.contains("loggedSets(in: sets"))
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        let plannedStart = try #require(actions.range(of: "func openPlannedEditor"))
        let plannedChunk = String(actions[plannedStart.lowerBound...].prefix(900))
        #expect(!plannedChunk.contains("WorkoutRepository.findOrCreateExercise"))
        let history = try source("Cadence/Cadence/Features/Train/SessionView+PlannedExercises.swift")
        #expect(!history.contains("WorkoutRepository.lastTimeSets"))
        let volume = try source("Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift")
        #expect(volume.contains("ModelContext(container)"))
        let refresh = try source("Cadence/Cadence/Features/Train/SessionView+Refresh.swift")
        #expect(refresh.contains("Task.detached"))
        #expect(refresh.contains("excludingID: sessionID"))
    }

    @Test func workoutOverflowUsesAStableFullHeightSheet() throws {
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(actions.contains("workoutMenuPresented = true"))
        #expect(!actions.contains("Menu {\n                Button { volumeSummaryPresented"))
        let sheet = try source("Cadence/Cadence/Features/Train/WorkoutOptionsSheet.swift")
        #expect(sheet.contains("presentationDetents([.large])"))
        for item in ["Volume Summary", "Workout details", "Partners",
                     "Restrict Equipment", "Workout settings", "Receiving live HR",
                     "Start Cool Down", "Save to Apple Health", "Delete workout"] {
            #expect(sheet.contains(item))
        }
        #expect(!sheet.contains("Edit plan"))
        #expect(!sheet.contains("session.editPlan"))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("WorkoutOptionsSheet(plan: plan"))
        #expect(rendering.contains("onDismiss: performWorkoutMenuAction"))
    }
}
