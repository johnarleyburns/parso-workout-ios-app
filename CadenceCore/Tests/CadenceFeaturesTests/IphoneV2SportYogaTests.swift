import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct IphoneV2SportYogaTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func liveMetricPriorityMatchesEachSport() {
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .run, indoor: false)
            == [.pace, .elapsed, .distance, .pulse])
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .walk, indoor: false)
            == [.distance, .elapsed, .pace, .pulse])
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .swim, indoor: false)
            == [.distance, .elapsed, .pace, .pulse])
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .cycle, indoor: true)
            == [.pulse, .elapsed, .distance, .speed])
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .cycle, indoor: false)
            == [.speed, .distance, .elapsed, .pulse])
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .rowing, indoor: false)
            == [.split, .distance, .elapsed, .pulse])
        #expect(CardioLiveMetricPresenter.orderedKinds(for: .other, indoor: false)
            == [.elapsed, .pulse, .distance])
    }

    @Test func unsupportedLiveReadingsUseDashInsteadOfZero() {
        let metrics = CardioLiveMetricPresenter.metrics(
            type: .run,
            indoor: false,
            elapsed: 300,
            distanceMeters: nil,
            paceSecPerKm: nil,
            speedMetersPerSecond: nil,
            heartRateBPM: nil,
            splitSecPer500m: nil)
        #expect(metrics.count == 4)
        #expect(metrics.first { $0.kind == .pace }?.value == "—")
        #expect(metrics.first { $0.kind == .distance }?.value == "—")
        #expect(metrics.first { $0.kind == .pulse }?.value == "—")
        #expect(metrics.first { $0.kind == .elapsed }?.value == "5:00")
    }

    @Test func liveMetricsUseRecordedValuesWhenPresent() {
        let metrics = CardioLiveMetricPresenter.metrics(
            type: .cycle,
            indoor: false,
            elapsed: 600,
            distanceMeters: 5000,
            paceSecPerKm: 300,
            speedMetersPerSecond: 8.0,
            heartRateBPM: 148,
            splitSecPer500m: nil)
        let speed = metrics.first { $0.kind == .speed }?.value ?? ""
        #expect(speed.contains("28.8"))
        #expect(metrics.first { $0.kind == .pulse }?.value.contains("148") == true)
        let rowing = CardioLiveMetricPresenter.metrics(
            type: .rowing, indoor: false, elapsed: 120,
            distanceMeters: 500, paceSecPerKm: nil, speedMetersPerSecond: nil,
            heartRateBPM: 150, splitSecPer500m: 125)
        #expect(rowing.first { $0.kind == .split }?.value == "2:05 /500m")
        let noSplit = CardioLiveMetricPresenter.metrics(
            type: .rowing, indoor: false, elapsed: 120,
            distanceMeters: 500, paceSecPerKm: nil, speedMetersPerSecond: nil,
            heartRateBPM: 150, splitSecPer500m: nil)
        #expect(noSplit.first { $0.kind == .split }?.value == "—")
    }

    @Test func boxingPhonePolicyKeepsDefaultsRangesAndStep() {
        #expect(BoxingIntervalPolicy.phoneDefaults.rounds == 8)
        #expect(BoxingIntervalPolicy.phoneDefaults.workSeconds == 180)
        #expect(BoxingIntervalPolicy.phoneDefaults.restSeconds == 60)
        #expect(BoxingIntervalPolicy.roundRange == 1...30)
        #expect(BoxingIntervalPolicy.workRange == 10...600)
        #expect(BoxingIntervalPolicy.restRange == 0...300)
        #expect(BoxingIntervalPolicy.phoneStepSeconds == 30)
        let plan = BoxingIntervalPolicy.plan(rounds: 8, workSeconds: 180, restSeconds: 60,
                                             warmupMinutes: 0, cooldownMinutes: 0)
        let watchReceived = IntervalPlan.custom(name: "Boxing", warmup: 0, rounds: 6,
                                                work: 180, rest: 60, cooldown: 0)
        #expect(plan.workRounds == 8)
        #expect(plan.phases.first { $0.kind == .work }?.duration == 180)
        #expect(plan.phases.first { $0.kind == .rest }?.duration == 60)
        #expect(watchReceived.workRounds == 6)
        #expect(watchReceived.phases.first { $0.kind == .work }?.duration == 180)
        #expect(watchReceived.phases.first { $0.kind == .rest }?.duration == 60)
        #expect(BoxingIntervalPolicy.clampRounds(0) == 1)
        #expect(BoxingIntervalPolicy.clampRounds(50) == 30)
        #expect(BoxingIntervalPolicy.clampWork(5) == 10)
        #expect(BoxingIntervalPolicy.clampRest(500) == 300)
    }

    @Test func boxingSetupUsesPhonePolicyAndSkipsModeSelectionAndPresets() throws {
        let setup = try source("Cadence/Cadence/Features/Intervals/IntervalSetupView.swift")
        #expect(setup.contains("IntervalSetupView"))
        #expect(setup.contains("if type == .boxing { return [] }"))
        #expect(setup.contains("if type == .boxing { return customPlan() }"))
        #expect(setup.contains("BoxingIntervalPolicy"))
        #expect(!setup.contains("case .steady"))
        let watch = try source("Cadence/Cadence Watch App Watch App/WatchIntervalSetupView.swift")
        #expect(watch.contains("WatchIntervalSetupView"))
    }

    @Test func phoneModeChooserMatchesWatchGlyphsAndLabels() throws {
        let mode = try source("Cadence/Cadence/Features/Cardio/CardioModeSelectionView.swift")
        #expect(mode.contains("PhoneCardioSteadyGlyph"))
        #expect(mode.contains("PhoneCardioIntervalsGlyph"))
        #expect(mode.contains("cardio.mode.steady"))
        #expect(mode.contains("cardio.mode.intervals"))
        #expect(mode.contains("Steady state"))
        #expect(mode.contains("Intervals"))
        let watch = try source("Cadence/Cadence Watch App Watch App/WatchCardioModeViews.swift")
        #expect(watch.contains("WatchSteadyStateGlyph"))
        #expect(watch.contains("WatchIntervalsGlyph"))
    }

    @Test func yogaGuidePausesOnceAndBackKeepsRemainingTimerPaused() throws {
        let player = try source("Cadence/Cadence/Features/Yoga/YogaRoutinePlayerView.swift")
        #expect(player.contains("onChange(of: showInfo)"))
        #expect(player.contains("runner.pause()"))
        #expect(!player.contains("showInfo.toggle()"))
        let pose = YogaPose(
            id: "tadasana",
            englishName: "Mountain Pose",
            sanskritName: "Tadasana",
            category: "standing",
            defaultHoldSeconds: 30,
            media: nil,
            text: ["en": YogaPoseText(name: "Mountain Pose", aliases: [],
                                       instructions: "Stand tall", cues: [],
                                       modifications: [], avoidIf: [], breathCue: "Breathe")],
            locales: ["en"])
        let step = YogaRoutinePlan.Step(id: 0, pose: pose, holdSeconds: 30,
                                        side: "none", cue: "", section: "")
        var runner = YogaRoutineRunner(plan: YogaRoutinePlan(
            id: "test", title: "Test", summary: "", level: "beginner", steps: [step]))
        runner.pause()
        let remaining = runner.remainingTotalSeconds
        runner.tick(by: 30)
        #expect(runner.remainingTotalSeconds == remaining)
        #expect(runner.isPaused)
        runner.resume()
        runner.tick(by: 1)
        #expect(runner.remainingTotalSeconds == remaining - 1)
    }

    @Test func outdoorLiveMetricsUseSharedPresenter() throws {
        let outdoor = try source("Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift")
        #expect(outdoor.contains("CardioLiveMetricPresenter.metrics("))
        #expect(outdoor.contains("CardioLiveMetricPresenter"))
    }
}
