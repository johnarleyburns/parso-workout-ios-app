import Foundation
import Testing
import CadenceWorkoutFeatures

struct WorkoutLayoutPolicyTests {
    @Test func actionRowsSplitOnlyBelow140Points() {
        #expect(WorkoutLayoutPolicy.actionRowLayout(innerWidth: 139) == .split)
        #expect(WorkoutLayoutPolicy.actionRowLayout(innerWidth: 140) == .single)
        #expect(WorkoutLayoutPolicy.actionRowLayout(innerWidth: 152) == .single)
    }

    @Test func actionsPinAt88PointsRemainingBody() {
        #expect(WorkoutLayoutPolicy.actionPlacement(remainingBodyHeight: 87) == .scroll)
        #expect(WorkoutLayoutPolicy.actionPlacement(remainingBodyHeight: 88) == .pinned)
    }

    @Test func metricCandidatesUseMeasuredWidths() {
        let widths = WorkoutLayoutPolicy.MetricWidths(
            display44: 120, display36: 100, display30: 84, title: 64, wrapped: 48)
        #expect(WorkoutLayoutPolicy.metricRole(availableWidth: 120, measured: widths) == .display44)
        #expect(WorkoutLayoutPolicy.metricRole(availableWidth: 119, measured: widths) == .display36)
        #expect(WorkoutLayoutPolicy.metricRole(availableWidth: 100, measured: widths) == .display36)
        #expect(WorkoutLayoutPolicy.metricRole(availableWidth: 99, measured: widths) == .display30)
        #expect(WorkoutLayoutPolicy.metricRole(availableWidth: 83, measured: widths) == .title)
        #expect(WorkoutLayoutPolicy.metricRole(availableWidth: 63, measured: widths) == .wrapped)
    }

    @Test func formattedMetricsKeepValueAndUnitWhole() {
        let cases: [(String, String, String)] = [
            ("0:12:34", "0:12:34", ""),
            ("1:42:37", "1:42:37", ""),
            ("12.48 mi", "12.48", "mi"),
            ("2,14 km", "2,14", "km"),
            ("9999 m", "9999", "m"),
            ("100 laps", "100", "laps")
        ]
        for (input, value, unit) in cases {
            let parts = WorkoutLayoutPolicy.splitMetric(input)
            #expect(parts.value == value)
            #expect(parts.unit == unit)
            #expect(parts.text == input)
            #expect(WorkoutLayoutPolicy.fullMetricText(input) == input)
        }
    }

    @Test func lapsAreIndependentAndUnknownPulseNeverZero() {
        #expect(WorkoutLayoutPolicy.lapParts(0).text == "0 laps")
        #expect(WorkoutLayoutPolicy.lapParts(100).text == "100 laps")
        #expect(WorkoutLayoutPolicy.pulseText(nil) == "—")
        #expect(WorkoutLayoutPolicy.pulseText(0) == "—")
        #expect(WorkoutLayoutPolicy.pulseText(-5) == "—")
        #expect(WorkoutLayoutPolicy.pulseText(.nan) == "—")
        #expect(WorkoutLayoutPolicy.pulseParts(nil).text == "— BPM")
        #expect(WorkoutLayoutPolicy.pulseText(142) == "142")
    }

    @Test func wrappedLinesNeverDropDigits() {
        #expect(WorkoutLayoutPolicy.wrappedLines(for: "12.48 mi") == ["12.48", "mi"])
        #expect(WorkoutLayoutPolicy.wrappedLines(for: "0:12:34") == ["0", "12", "34"])
        #expect(WorkoutLayoutPolicy.wrappedLines(for: "9999 m") == ["9999", "m"])
    }

    @Test func entryOrdinalNeverInventsADenominator() {
        #expect(WatchSetEntryPolicy.ordinal(completedWorkingSets: 0, plannedWorkingSets: 3,
                                            hasKnownTarget: true) == .planned(current: 1, total: 3))
        #expect(WatchSetEntryPolicy.ordinal(completedWorkingSets: 3, plannedWorkingSets: 3,
                                            hasKnownTarget: true) == .planned(current: 3, total: 3))
        #expect(WatchSetEntryPolicy.ordinal(completedWorkingSets: 2, plannedWorkingSets: 0,
                                            hasKnownTarget: false) == .completed(2))
        #expect(WatchSetEntryPolicy.ordinal(completedWorkingSets: 0, plannedWorkingSets: 0,
                                            hasKnownTarget: false) == nil)
    }

    @Test func entryFocusAndBoundsFollowDraft() {
        #expect(WatchSetEntryPolicy.initialFocus(isLoadAvailable: true) == .weight)
        #expect(WatchSetEntryPolicy.initialFocus(isLoadAvailable: false) == .reps)
        #expect(WatchSetEntryPolicy.clampedWeight(500, to: 0...300) == 300)
        #expect(WatchSetEntryPolicy.clampedWeight(-5, to: 0...300) == 0)
        #expect(WatchSetEntryPolicy.clampedReps(120) == 100)
        #expect(WatchSetEntryPolicy.clampedReps(0) == 1)
        #expect(WatchSetEntryPolicy.lifterChipBesideName(performerCount: 1, fits: true) == false)
        #expect(WatchSetEntryPolicy.lifterChipBesideName(performerCount: 2, fits: true) == true)
        #expect(WatchSetEntryPolicy.lifterChipBesideName(performerCount: 2, fits: false) == false)
        #expect(WatchSetEntryPolicy.lifterText(performerCount: 1, currentName: "Me", isOwner: true) == nil)
        #expect(WatchSetEntryPolicy.lifterText(performerCount: 2, currentName: "Sam", isOwner: false) == "Sam")
    }
}
