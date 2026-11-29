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

    @Test func setEditorDetentUsesTheSharedHeightMetric() throws {
        let shared = try source("Cadence/Cadence/Features/Train/SessionViewShared.swift")
        #expect(shared.contains("SetEditorSheetMetrics.preferredHeight(maxDetent: context.maxDetentValue)"))
    }

    /// The first "+" used to block on several redundant SwiftData history scans
    /// before the sheet could appear. The render cache already holds those
    /// values; keep at most one repository fallback for exercises with no cache
    /// context (planned-only movements).
    @Test func setEditorUsesTheRenderCacheBeforeScanningHistoryAgain() throws {
        let defaults = try source("Cadence/Cadence/Features/Train/SessionView+SetDefaults.swift")
        #expect(defaults.contains("pc?.priorSamples"))
        #expect(defaults.components(separatedBy: "WorkoutRepository.lastTimeSets").count - 1 <= 1)
        #expect(defaults.components(separatedBy: "WorkoutRepository.lastWorkingSet").count - 1 <= 1)
    }
}
