import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Phase 4 of the iPhone/iPad redesign (SPEC §4.8, §4.9, §4.12): presentation
/// logic for Cardio, Intervals/Boxing, HR Connect, and Yoga. Rendered layout is
/// verified on device; these cover the small pure decisions behind those
/// screens without changing the existing engines.
struct RedesignPhase4Tests {
    // MARK: Cardio start

    @Test func allActivitiesListsTheMockupOrderAndExactLabels() {
        let rows = RedesignCardioStartPresenter.activities
        #expect(rows.map(\.title) == [
            "Run", "Walk", "Cycle", "Swim", "Rowing", "Elliptical",
            "Stair Climber", "Dance", "Other", "Custom activity"
        ])
        #expect(rows.map(\.kind).contains(.cardio(.run)))
        #expect(rows.map(\.kind).contains(.cardio(.stairClimber)))
        #expect(rows.map(\.kind).contains(.cardio(.other)))
        #expect(rows.last?.kind == .custom)
    }

    @Test func cardioActivityValueShowsIndoorOutdoorOnlyForGPSTypes() {
        #expect(RedesignCardioStartPresenter.activityValue(type: .run, indoor: false)
            == "Run · Outdoor")
        #expect(RedesignCardioStartPresenter.activityValue(type: .run, indoor: true)
            == "Run · Indoor")
        #expect(RedesignCardioStartPresenter.activityValue(type: .stairClimber, indoor: true)
            == "Stair Climber")
        #expect(RedesignCardioStartPresenter.activityValue(type: .other, indoor: false)
            == "Other")
    }

    @Test func optionalWarmupCoolDownAndGoalValuesMatchTheStartRows() {
        #expect(RedesignCardioStartPresenter.phaseValue(enabled: false, minutes: 5) == "Off")
        #expect(RedesignCardioStartPresenter.phaseValue(enabled: true, minutes: 5) == "5 min")
        #expect(RedesignCardioStartPresenter.goalValue(meters: nil) == "None")
        #expect(RedesignCardioStartPresenter.goalValue(meters: 5000) == "5.00 km")
    }

    @Test func cardioStartHeroUsesTheSuggestionCopyWhenPresent() {
        let suggestion = CardioSuggestion(
            type: .run, durationMinutes: 30, intensity: .easy, indoor: false,
            warmupMinutes: 5, cooldownMinutes: 5,
            rationale: "Light day after lifting.", citationIDs: [])
        let display = RedesignCardioStartPresenter.hero(type: .run, suggestion: suggestion)
        #expect(display.title == "Easy run")
        #expect(display.detail == "30 min · Easy")
        #expect(display.rationale == "Light day after lifting.")
    }

    @Test func cardioStartHeroFallsBackToTheChosenActivityAndSuggestedMinutes() {
        let display = RedesignCardioStartPresenter.hero(
            type: .stairClimber, suggestion: nil, suggestedMinutes: 20)
        #expect(display.title == "Stair Climber")
        #expect(display.detail == "20 min")
        #expect(display.rationale == nil)
    }

    @Test func intervalPlanSelectionMapsCatalogPresetsAndLeavesBoxingCustomAlone() {
        let tabata = IntervalProtocolCatalog.option(id: "tabata").plan
        #expect(RedesignCardioStartPresenter.catalogIntervalID(for: tabata) == "tabata")
        #expect(RedesignCardioStartPresenter.catalogIntervalID(for: .boxing(rounds: 8)) == nil)
        #expect(RedesignCardioStartPresenter.catalogIntervalID(
            for: .custom(name: "HIIT", warmup: 0, rounds: 4, work: 30, rest: 30, cooldown: 0)) == nil)
    }

    @Test func cardIOIntervalSelectionKeepsACustomOrBoxingPlanForStart() {
        var selection = CardioIntervalSelection(storedID: nil)
        #expect(selection.protocolID == "tabata")
        selection.select(plan: IntervalProtocolCatalog.option(id: "gibala").plan)
        #expect(selection.protocolID == "gibala")
        #expect(selection.plan.name == "Gibala")
        let boxing = IntervalPlan.boxing(rounds: 8, round: 180, rest: 60)
        selection.select(plan: boxing)
        #expect(selection.plan == boxing)
        #expect(selection.title == "Boxing")
        selection.select("rehit")
        #expect(selection.protocolID == "rehit")
        #expect(selection.plan.name == "REHIT")
    }

    // MARK: Cardio live + summary

    @Test func liveCardioMetricOrderLeadsWithTimeAndEndsWithHeartRate() {
        let metrics = RedesignCardioLivePresenter.metrics(
            type: .run, indoor: false, elapsed: 1458, distanceMeters: 4120,
            paceSecPerKm: 341, speedMetersPerSecond: nil, heartRateBPM: 142,
            splitSecPer500m: nil)
        #expect(metrics.map(\.kind) == [.elapsed, .distance, .pace, .pulse])
        #expect(metrics.map(\.title) == ["Time", "Distance", "Pace", "Heart rate"])
        #expect(metrics.first { $0.kind == .distance }?.value == "4.12")
        #expect(metrics.first { $0.kind == .distance }?.unit == "km")
        #expect(metrics.first { $0.kind == .pace }?.value == "5:41")
        #expect(metrics.first { $0.kind == .pace }?.unit == "/km")
        #expect(metrics.first { $0.kind == .pulse }?.value == "142")
        #expect(metrics.first { $0.kind == .pulse }?.unit == "bpm")
    }

    @Test func liveCardioMarksMissingSensorValuesWithDash() {
        let metrics = RedesignCardioLivePresenter.metrics(
            type: .run, indoor: false, elapsed: 300, distanceMeters: nil,
            paceSecPerKm: nil, speedMetersPerSecond: nil, heartRateBPM: nil,
            splitSecPer500m: nil)
        #expect(metrics.first { $0.kind == .pulse }?.value == "—")
        #expect(metrics.first { $0.kind == .pulse }?.unit == nil)
    }

    @Test func cardioSummaryBuildsTheFourNumbersAndOnDemandRows() {
        let interval = IntervalSummary(
            protocolName: "Tabata", rounds: 8,
            workSeconds: 20, restSeconds: 10, warmupSeconds: 300,
            cooldownSeconds: 300, completedRounds: 8)
        let data = WorkoutSummaryData(
            kind: .cardio, title: "Easy run", date: Date(timeIntervalSince1970: 0),
            durationSec: 1804, distanceM: 5210, paceSecPerKm: 346,
            avgHR: 141, maxHR: 163,
            route: [(lat: 1, lon: 1), (lat: 1.1, lon: 1.1)],
            interval: interval)
        let display = RedesignCardioSummaryPresenter.make(data: data)
        #expect(display.completionTitle == "Easy run complete")
        #expect(display.metrics.map(\.title) == ["TIME", "DISTANCE", "AVG PACE", "AVG HEART RATE"])
        #expect(display.metrics.map(\.value) == ["30:04", "5.21 km", "5:46 /km", "141"])
        #expect(display.rows.contains { $0.id == .heartRate && $0.value == "Max 163" })
        #expect(display.rows.contains { $0.id == .route })
        #expect(display.rows.contains { $0.id == .warmCool && $0.value == "5 + 5 min" })
        #expect(display.rows.contains { $0.id == .intervals })
    }

    @Test func autoPausedBannerUsesTheMockupCopy() {
        #expect(RedesignCardioLivePresenter.autoPausedMessage
            == "Paused automatically. No movement detected.")
    }

    // MARK: Intervals + HR Connect

    @Test func intervalProtocolRowsUseTheRealPresetDescriptionsAndIncludeBoxingAndCustom() {
        let rows = RedesignIntervalsPresenter.protocolRows
        #expect(rows.map(\.title) == [
            "Tabata", "Norwegian 4×4", "Gibala", "SIT (Wingate)", "REHIT",
            "10-20-30", "Gillen", "Boxing", "Custom"
        ])
        let tabata = rows.first { $0.title == "Tabata" }
        #expect(tabata?.subtitle.contains("20s") == true)
        #expect(tabata?.subtitle.contains("8") == true)
        #expect(rows.first { $0.id == .boxing } != nil)
        #expect(rows.first { $0.id == .custom } != nil)
    }

    @Test func boxingRowsShowRoundsAndDurationsFromThePhonePolicy() {
        let defaults = BoxingIntervalPolicy.phoneDefaults
        let rows = RedesignIntervalsPresenter.boxingRows(
            rounds: defaults.rounds, workSeconds: defaults.workSeconds,
            restSeconds: defaults.restSeconds, warmupMinutes: 3, cooldownMinutes: 3)
        #expect(rows.map(\.title) == ["Rounds", "Round", "Rest", "Warm-up", "Cool-down"])
        #expect(rows.map(\.value) == ["8", "3 min", "1 min", "3 min", "3 min"])
    }

    @Test func hrConnectRowStatusReflectsLiveWatchAndConnectedStrap() {
        #expect(RedesignHRConnectPresenter.appleWatchStatus(available: true, bpm: 128) == "Live")
        #expect(RedesignHRConnectPresenter.appleWatchStatus(available: true, bpm: nil) == "Connect")
        #expect(RedesignHRConnectPresenter.appleWatchStatus(available: false, bpm: nil) == "Unavailable")
        #expect(RedesignHRConnectPresenter.chestStrapStatus(connected: true) == "Connected")
        #expect(RedesignHRConnectPresenter.chestStrapStatus(connected: false) == "Connect")
        #expect(RedesignHRConnectPresenter.showsEstimate(
            watchBPM: nil, strapConnected: false, allowsEstimate: true))
        #expect(!RedesignHRConnectPresenter.showsEstimate(
            watchBPM: 120, strapConnected: false, allowsEstimate: true))
        #expect(!RedesignHRConnectPresenter.showsEstimate(
            watchBPM: nil, strapConnected: true, allowsEstimate: true))
    }

    // MARK: Yoga

    @Test func yogaSideLabelAndPoseDisplayKeepExistingRunnerSemantics() {
        #expect(RedesignYogaPresenter.sideLabel("right") == "Right side")
        #expect(RedesignYogaPresenter.sideLabel("left") == "Left side")
        #expect(RedesignYogaPresenter.sideLabel("none") == nil)
        #expect(RedesignYogaPresenter.sideLabel("") == nil)

        let pose = YogaPose(
            id: "warrior-ii", englishName: "Warrior II", sanskritName: "Virabhadrasana II",
            category: "standing", defaultHoldSeconds: 30, media: nil,
            text: ["en": YogaPoseText(
                name: "Warrior II", aliases: [], instructions: "", cues: [],
                modifications: [], avoidIf: [], breathCue: "")],
            locales: ["en"])
        let nextPose = YogaPose(
            id: "tree", englishName: "Tree Pose", sanskritName: "", category: "standing",
            defaultHoldSeconds: 30, media: nil,
            text: ["en": YogaPoseText(
                name: "Tree Pose", aliases: [], instructions: "", cues: [],
                modifications: [], avoidIf: [], breathCue: "")],
            locales: ["en"])
        let step = YogaRoutinePlan.Step(
            id: 0, pose: pose, holdSeconds: 32, side: "right", cue: "", section: "")
        let next = YogaRoutinePlan.Step(
            id: 1, pose: nextPose, holdSeconds: 30, side: "none", cue: "", section: "")
        let display = RedesignYogaPresenter.poseDisplay(
            step: step, remainingSeconds: 32, nextStep: next,
            progress: 0.25, isPaused: false, locale: Locale(identifier: "en"))
        #expect(display.name == "Warrior II")
        #expect(display.sideLabel == "Right side")
        #expect(display.remainingText == "0:32")
        #expect(display.nextPoseName == "Tree Pose")
        #expect(display.isPaused == false)
    }

    @Test func yogaSummaryUsesExistingTimeAndPoseCounts() {
        let pose = YogaPose(
            id: "mountain", englishName: "Mountain Pose", sanskritName: "",
            category: "standing", defaultHoldSeconds: 30, media: nil,
            text: ["en": YogaPoseText(
                name: "Mountain Pose", aliases: [], instructions: "", cues: [],
                modifications: [], avoidIf: [], breathCue: "")],
            locales: ["en"])
        let steps = (0..<3).map { index in
            YogaRoutinePlan.Step(id: index, pose: pose, holdSeconds: 30,
                                 side: "none", cue: "", section: "")
        }
        let plan = YogaRoutinePlan(id: "morning", title: "Morning flow",
                                   summary: "", level: "beginner", steps: steps)
        let summary = RedesignYogaPresenter.summary(
            plan: plan, practiceSeconds: 1214, completedSteps: 3)
        #expect(summary.title == "Flow complete")
        #expect(summary.routineTitle == "Morning flow")
        #expect(summary.metrics.map(\.title) == ["TIME", "POSES"])
        #expect(summary.metrics.map(\.value) == ["20:14", "3"])
        #expect(summary.rows.first { $0.id == .poses }?.value == "3/3")
    }

    @Test func yogaFeaturedPlanPrefersTheScheduledTitleThenTheFirstPlan() {
        let pose = YogaPose(
            id: "mountain", englishName: "Mountain Pose", sanskritName: "",
            category: "standing", defaultHoldSeconds: 30, media: nil,
            text: [:], locales: ["en"])
        func plan(_ id: String, _ title: String) -> YogaRoutinePlan {
            YogaRoutinePlan(id: id, title: title, summary: "", level: "beginner",
                            steps: [YogaRoutinePlan.Step(id: 0, pose: pose, holdSeconds: 30,
                                                         side: "none", cue: "", section: "")])
        }
        let plans = [plan("morning", "Morning flow"), plan("back", "Back care")]
        #expect(RedesignYogaPresenter.featuredPlan(plans: plans, scheduledTitle: "Back care")?.id == "back")
        #expect(RedesignYogaPresenter.featuredPlan(plans: plans, scheduledTitle: "Missing")?.id == "morning")
        #expect(RedesignYogaPresenter.featuredPlan(plans: [], scheduledTitle: nil) == nil)
    }
}
