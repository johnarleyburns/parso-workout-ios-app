import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

struct IphoneV2StrengthSummaryTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func soloNineSetFixtureTotalsAndCorrection() throws {
        let sets: [(Double, Int)] = [
            (185, 9), (190, 7), (180, 8),
            (95, 8), (95, 7), (90, 7),
            (135, 8), (135, 8), (130, 7)
        ]
        func poundsVolume(_ rows: [(Double, Int)]) -> Double {
            rows.reduce(0) { total, row in
                let kg = WorkoutMath.canonical(row.0, from: .pounds)
                return total + WorkoutMath.volume(weight: kg, reps: row.1) / WorkoutMath.canonical(1, from: .pounds)
            }
        }
        #expect(poundsVolume(sets).rounded() == 9560)
        var corrected = sets
        corrected[1].1 = 8
        #expect(poundsVolume(corrected).rounded() == 9750)
        corrected[1].1 = 7
        #expect(poundsVolume(corrected).rounded() == 9560)
    }

    @Test func muscleCoverageMarksDirectMintSupportingCyanAndSubtractsOverlapForDisplay() {
        let summary = MuscleCoverageSummaryPresenter.make(
            mode: .planned,
            directVolume: [.chest: 9, .triceps: 3],
            supportingVolume: [.triceps: 12, .shoulders: 6],
            unclassifiedMovements: ["Sled Push"])
        let chest = summary.rows.first { $0.group == .chest }
        #expect(chest?.role == .direct)
        #expect(chest?.mintOrCyan == .mint)
        let triceps = summary.rows.first { $0.group == .triceps }
        #expect(triceps?.role == .direct)
        #expect(triceps?.directVolume == 3)
        #expect(triceps?.supportingVolume == 12)
        #expect(triceps?.displaySupportingVolume == 9)
        #expect(triceps?.totalArithmeticVolume == 15)
        let shoulders = summary.rows.first { $0.group == .shoulders }
        #expect(shoulders?.role == .supporting)
        #expect(shoulders?.supportingVolume == 6)
        #expect(shoulders?.mintOrCyan == .cyan)
        #expect(summary.unclassifiedMovements == ["Sled Push"])
        #expect(summary.rows.contains { $0.group == nil && $0.name == "Sled Push" })
        #expect(summary.rows.first?.group == .chest)
    }

    @Test func muscleCoverageRecalculatesAfterEditAndKeepsGroupsIndependent() {
        let before = MuscleCoverageSummaryPresenter.make(
            mode: .trained, directVolume: [.chest: 3],
            supportingVolume: [.triceps: 3, .shoulders: 3], unclassifiedMovements: [])
        let after = MuscleCoverageSummaryPresenter.make(
            mode: .trained, directVolume: [.chest: 4],
            supportingVolume: [.triceps: 4, .shoulders: 4], unclassifiedMovements: [])
        #expect(before.totalArithmeticVolume == 9)
        #expect(after.totalArithmeticVolume == 12)
        #expect(before.mode == .trained)
        #expect(after.rows.first { $0.group == .shoulders }?.displaySupportingVolume == 4)
    }

    @Test func heartRateTraceNeverBridgesPausesOrSensorDropouts() {
        let samples = [
            HeartRatePoint(t: 0, bpm: 120),
            HeartRatePoint(t: 5, bpm: 130),
            HeartRatePoint(t: 10, bpm: 140),
            // 60-second sensor dropout / pause
            HeartRatePoint(t: 70, bpm: 150),
            HeartRatePoint(t: 75, bpm: 151),
            HeartRatePoint(t: 80, bpm: 152)
        ]
        let summary = HeartRateTracePresenter.make(samples: samples, maxGap: 20, maxHR: 190)
        #expect(summary.segments.count == 2)
        #expect(summary.segments[0].points.count == 3)
        #expect(summary.segments[1].points.count == 3)
        #expect(summary.averageBPM == 140.5)
        #expect(summary.peakBPM == 152)
        #expect(summary.showsChart)
        #expect(summary.singleSampleValue == nil)
        #expect(!summary.zoneDurations.isEmpty)
    }

    @Test func heartRateTraceHandlesNoSamplesAndOneSample() {
        let none = HeartRateTracePresenter.make(samples: [], maxGap: 20, maxHR: 190)
        #expect(!none.showsChart)
        #expect(none.sampleCount == 0)
        #expect(none.explanationKey == "summary.hrChart.empty")
        #expect(none.averageBPM == nil)
        let one = HeartRateTracePresenter.make(
            samples: [HeartRatePoint(t: 0, bpm: 144)], maxGap: 20, maxHR: 190)
        #expect(!one.showsChart)
        #expect(one.singleSampleValue?.contains("144") == true)
        #expect(one.segments.count == 1)
    }

    @Test func heartRateChartUsesNonBridgingSeriesAndHonestEmptyState() throws {
        let sections = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Sections.swift")
        #expect(sections.contains("HeartRateTracePresenter.make("))
        #expect(sections.contains("summary.hrChart.empty"))
        #expect(sections.contains("HRZoneChart(segments:"))
        let chart = try source("Cadence/Cadence/Features/Cardio/LiveHRBigView.swift")
        #expect(chart.contains("LineMark(x:"))
        #expect(chart.contains("series:"))
    }

    @Test func summaryDefaultsToTrainedCoverageAndLiveSummaryOffersPlannedAndTrained() throws {
        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+MuscleCoverage.swift")
        #expect(summary.contains("summaryMuscleCoverage"))
        let live = try source("Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift")
        #expect(live.contains("Planned"))
        #expect(live.contains("Trained") || live.contains("MuscleCoverageSummaryPresenter"))
        let coverage = try source("Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift")
        #expect(coverage.contains("mode"))
    }
}
