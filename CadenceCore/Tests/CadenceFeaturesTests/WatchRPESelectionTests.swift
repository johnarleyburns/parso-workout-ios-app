import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

@Suite struct WatchRPESelectionTests {
    @Test(arguments: [1, 10])
    func boundariesStoreModeLocalValue(_ n: Int) {
        var mode: WatchEffortMode = .rpe
        var value: Double?
        WatchRPESelection.apply(n, mode: mode, value: &value)
        #expect(mode == .rpe)
        #expect(value == Double(n))
        #expect(mode.rpeValue(from: value) == Double(n))
    }

    @Test func noneClearsEffortWithoutChangingMode() {
        var mode: WatchEffortMode = .rir
        var value: Double? = 2
        WatchRPESelection.apply(nil, mode: mode, value: &value)
        #expect(mode == .rir)
        #expect(value == nil)
    }

    @Test func choosingKeepsRIRValuesInRIRUnits() {
        var mode: WatchEffortMode = .rir
        var value: Double? = 2
        WatchRPESelection.apply(7, mode: mode, value: &value)
        #expect(mode == .rir)
        #expect(value == 7)
        #expect(mode.rpeValue(from: value) == 3)
        #expect(WatchRPESelection.options == Array(1...10))
    }

    @Test func switchingModePreservesTheUnderlyingEffort() {
        var mode: WatchEffortMode = .rpe
        var value: Double? = 8
        WatchRPESelection.switchMode(.rir, mode: &mode, value: &value)
        #expect(mode == .rir)
        #expect(value == 2)
        #expect(mode.rpeValue(from: value) == 8)
        WatchRPESelection.switchMode(.rpe, mode: &mode, value: &value)
        #expect(mode == .rpe)
        #expect(value == 8)
    }

    @Test func rowCopyDoesNotMixRPEAndRIRMeanings() {
        #expect(WatchRPESelection.rowTitle(8, mode: .rpe) == "RPE 8")
        #expect(WatchRPESelection.rowSubtitle(8, mode: .rpe) == "2 reps left")
        #expect(WatchRPESelection.rowTitle(2, mode: .rir) == "RIR 2")
        #expect(WatchRPESelection.rowSubtitle(2, mode: .rir) == "RPE 8")
    }
}
